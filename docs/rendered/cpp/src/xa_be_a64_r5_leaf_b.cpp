// [Alien pure view (cpp) | 37 fns, 0 structs | 0 effectful]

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
inline AlVal al_quasiquote(AlVal x) { return x; }
inline AlVal al_unquote(AlVal x) { return x; }
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}

/// Shared NEON BT.601 RGB->YCbCr 4-pixel helper (R=v3, G=v4, B=v5 8h -> Y=v28, Cb=v29, Cr=v30 8h).
/// Hoisted constants: v20=19595, v21=38470, v22=7471, v23=-27439, v24=32768, v25=8421375, v26=-11059, v27=-21709, v31=-5329.
// local
[[nodiscard]] AlVal xa_r5a_ycc4_half(auto is_hi, auto a) {
  const auto uop = (al_truthy(is_hi) ? int64_t{1863361536} : int64_t{789619712});
  const auto nop = (al_truthy(is_hi) ? int64_t{1314998272} : int64_t{241256448});
  [[maybe_unused]] const auto _x_th_1 = a;
  [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r4a_r2(uop, int64_t{16}, int64_t{3}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r2(uop, int64_t{17}, int64_t{4}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r4a_r2(uop, int64_t{18}, int64_t{5}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("v-mov"), int64_t{19}, int64_t{24}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(xa_r4a_r3(int64_t{1319146496}, int64_t{19}, int64_t{16}, int64_t{20}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(xa_r4a_r3(int64_t{1319146496}, int64_t{19}, int64_t{17}, int64_t{21}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r4a_r3(int64_t{1319146496}, int64_t{19}, int64_t{18}, int64_t{22}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(xa_r4a_r2(int64_t{1328546816}, int64_t{19}, int64_t{19}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(xa_r4a_r2(nop, int64_t{28}, int64_t{19}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("v-mov"), int64_t{19}, int64_t{25}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(xa_r4a_r3(int64_t{1319146496}, int64_t{19}, int64_t{16}, int64_t{26}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(xa_r4a_r3(int64_t{1319146496}, int64_t{19}, int64_t{17}, int64_t{27}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(xa_r4a_r3(int64_t{1319146496}, int64_t{19}, int64_t{18}, int64_t{24}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(xa_r4a_r2(int64_t{1328546816}, int64_t{19}, int64_t{19}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(xa_r4a_r2(nop, int64_t{29}, int64_t{19}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("v-mov"), int64_t{19}, int64_t{25}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(xa_r4a_r3(int64_t{1319146496}, int64_t{19}, int64_t{16}, int64_t{24}), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(xa_r4a_r3(int64_t{1319146496}, int64_t{19}, int64_t{17}, int64_t{23}), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(xa_r4a_r3(int64_t{1319146496}, int64_t{19}, int64_t{18}, int64_t{31}), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(xa_r4a_r2(int64_t{1328546816}, int64_t{19}, int64_t{19}), _x_th_20);
  return al_cons(xa_r4a_r2(nop, int64_t{30}, int64_t{19}), _x_th_21);
}

/// Shared NEON RGB->YCbCr 8-pixel half-step from (v0=R, v1=G, v2=B 16b) -> v6=Y(16b), v7=Cb(16b), [sp+cr-off]=Cr(8b).
// local
[[nodiscard]] AlVal xa_r5a_ycc_row8(auto is_hi, auto cr_off, auto a) {
  const auto uop = (al_truthy(is_hi) ? int64_t{1862837248} : int64_t{789095424});
  const auto qop = (al_truthy(is_hi) ? int64_t{1847666688} : int64_t{773924864});
  [[maybe_unused]] const auto _x_th_1 = xa_r5a_ycc4_half(
    true,
    xa_r5a_ycc4_half(
      nullptr,
      [&]() -> AlVal {
        [[maybe_unused]] const auto _x_th_1 = a;
        [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r4a_r2(uop, int64_t{3}, int64_t{0}), _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r2(uop, int64_t{4}, int64_t{1}), _x_th_2);
        return al_cons(xa_r4a_r2(uop, int64_t{5}, int64_t{2}), _x_th_3);
      }()
    )
  );
  [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r4a_r2(qop, int64_t{6}, int64_t{28}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r2(qop, int64_t{7}, int64_t{29}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{3}, int64_t{30}), _x_th_3);
  return al_cons(al_list(
    al_sym("str-d"),
    int64_t{3},
    int64_t{31},
    al_if(al_truthy(is_hi), [&]() { return (cr_off + int64_t{8}); }, [&]() { return cr_off; })
  ), _x_th_4);
}

/// Hoist BT.601 RGB->YCbCr constants into v20..v27, v31.
// local
[[nodiscard]] AlVal xa_r5a_hoist_rgb_ycc(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_r5a_dup_s4_full(int64_t{20}, int64_t{19595}, _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_r5a_dup_s4_full(int64_t{21}, int64_t{38470}, _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_r5a_dup_s4_full(int64_t{22}, int64_t{7471}, _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = xa_r5a_dup_s4_full(int64_t{23}, int64_t{-27439}, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = xa_r5a_dup_s4_full(int64_t{24}, int64_t{32768}, _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = xa_r5a_dup_s4_full(int64_t{25}, int64_t{8421375}, _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = xa_r5a_dup_s4_full(int64_t{26}, int64_t{-11059}, _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = xa_r5a_dup_s4_full(int64_t{27}, int64_t{-21709}, _x_th_8);
  return xa_r5a_dup_s4_full(int64_t{31}, int64_t{-5329}, _x_th_9);
}

/// Emit AArch64 NEON single-row color kernels: flt 9 bpp=3/4 (1:1 YCbCr->RGB24/RGBA32),
/// flt 10 bpp=3/4 (4:2:0 fancy row YCbCr->RGB24/RGBA32), and flt 11 bpp=11 (RGB24->4:2:0 strip pair).
/// Entry: x0=flt, x1=dp, x2=rp, x3=pp, x4=rb, x5=bpp, x15=fbm>>12. Uses only x0..x17, v0..v7, v16..v31!
// local
[[nodiscard]] AlVal xa_r5a_color_row_onto(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{9}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_c9"), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{11}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_c11"), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{10}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_col_z"), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{13}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_nv12"), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{3}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_c10r"), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{4}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_color"), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("lbl"), ".Lr5a_c10r"), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("add-i"), int64_t{8}, int64_t{4}, int64_t{1}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("ubfm"), int64_t{8}, int64_t{8}, int64_t{1}, int64_t{63}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("cmp-i"), int64_t{8}, int64_t{10}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_col_z"), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("cmp-i"), int64_t{4}, int64_t{20}), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_col_z"), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("sub-i"), int64_t{6}, int64_t{8}, int64_t{2}), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{6}, int64_t{3}, int64_t{63}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{6}, int64_t{60}, int64_t{59}), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("sub-i"), int64_t{7}, int64_t{4}, int64_t{4}), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{7}, int64_t{4}, int64_t{63}), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{7}, int64_t{60}, int64_t{59}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("cmp-r"), int64_t{7}, int64_t{6}), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr5a_c10m"), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("mov-rr"), int64_t{6}, int64_t{7}), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("lbl"), ".Lr5a_c10m"), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("cbz"), int64_t{6}, ".Lr5a_col_z"), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("add-r"), int64_t{9}, int64_t{3}, int64_t{8}), _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("add-r"), int64_t{10}, int64_t{9}, int64_t{8}), _x_th_32);
  [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("add-r"), int64_t{11}, int64_t{10}, int64_t{8}), _x_th_33);
  [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{2}), _x_th_34);
  [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("mov-rr"), int64_t{12}, int64_t{6}), _x_th_35);
  [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{3}), _x_th_36);
  [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_c10a3"), _x_th_37);
  [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{8}), _x_th_38);
  [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("b"), ".Lr5a_c10h"), _x_th_39);
  [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("lbl"), ".Lr5a_c10a3"), _x_th_40);
  [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{6}), _x_th_41);
  [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("lbl"), ".Lr5a_c10h"), _x_th_42);
  [[maybe_unused]] const auto _x_th_44 = xa_r5a_dup_s4_full(int64_t{20}, int64_t{91881}, _x_th_43);
  [[maybe_unused]] const auto _x_th_45 = xa_r5a_dup_s4_full(int64_t{21}, int64_t{-22554}, _x_th_44);
  [[maybe_unused]] const auto _x_th_46 = xa_r5a_dup_s4_full(int64_t{22}, int64_t{-46802}, _x_th_45);
  [[maybe_unused]] const auto _x_th_47 = xa_r5a_dup_s4_full(int64_t{23}, int64_t{116130}, _x_th_46);
  [[maybe_unused]] const auto _x_th_48 = xa_r5a_dup_s4_full(int64_t{24}, int64_t{32768}, _x_th_47);
  [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("movz"), int64_t{14}, int64_t{128}, int64_t{0}), _x_th_48);
  [[maybe_unused]] const auto _x_th_50 = al_cons(xa_r4a_r2(int64_t{1308756992}, int64_t{26}, int64_t{14}), _x_th_49);
  [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("movz"), int64_t{14}, int64_t{8}, int64_t{0}), _x_th_50);
  [[maybe_unused]] const auto _x_th_52 = al_cons(xa_r4a_r2(int64_t{1308756992}, int64_t{27}, int64_t{14}), _x_th_51);
  [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("movn"), int64_t{13}, int64_t{0}, int64_t{0}), _x_th_52);
  [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("movz"), int64_t{14}, int64_t{255}, int64_t{0}), _x_th_53);
  [[maybe_unused]] const auto _x_th_55 = al_cons(xa_r4a_r2(int64_t{1308691456}, int64_t{19}, int64_t{14}), _x_th_54);
  [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("lbl"), ".Lr5a_c10lp"), _x_th_55);
  [[maybe_unused]] const auto _x_th_57 = xa_r5a_fancy_ch(int64_t{3}, int64_t{9}, int64_t{4}, int64_t{5}, true, _x_th_56);
  [[maybe_unused]] const auto _x_th_58 = xa_r5a_fancy_ch(int64_t{10}, int64_t{11}, int64_t{6}, int64_t{7}, true, _x_th_57);
  [[maybe_unused]] const auto _x_th_59 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{0}, int64_t{2}), _x_th_58);
  [[maybe_unused]] const auto _x_th_60 = al_cons(xa_r4a_r2(int64_t{1862837248}, int64_t{1}, int64_t{0}), _x_th_59);
  [[maybe_unused]] const auto _x_th_61 = al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{0}, int64_t{0}), _x_th_60);
  [[maybe_unused]] const auto _x_th_62 = xa_r5a_jpeg_ycc8(int64_t{0}, int64_t{4}, int64_t{6}, _x_th_61);
  [[maybe_unused]] const auto _x_th_63 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{16}, int64_t{28}), _x_th_62);
  [[maybe_unused]] const auto _x_th_64 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{17}, int64_t{29}), _x_th_63);
  [[maybe_unused]] const auto _x_th_65 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{18}, int64_t{30}), _x_th_64);
  [[maybe_unused]] const auto _x_th_66 = xa_r5a_jpeg_ycc8(int64_t{1}, int64_t{5}, int64_t{7}, _x_th_65);
  [[maybe_unused]] const auto _x_th_67 = al_cons(xa_r4a_r2(int64_t{1847666688}, int64_t{16}, int64_t{28}), _x_th_66);
  [[maybe_unused]] const auto _x_th_68 = al_cons(xa_r4a_r2(int64_t{1847666688}, int64_t{17}, int64_t{29}), _x_th_67);
  [[maybe_unused]] const auto _x_th_69 = al_cons(xa_r4a_r2(int64_t{1847666688}, int64_t{18}, int64_t{30}), _x_th_68);
  [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{4}), _x_th_69);
  [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_c10s4"), _x_th_70);
  [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("raw-u32"), int64_t{1285505072}), _x_th_71);
  [[maybe_unused]] const auto _x_th_73 = al_cons(sexp(al_sym("b"), ".Lr5a_c10nx"), _x_th_72);
  [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("lbl"), ".Lr5a_c10s4"), _x_th_73);
  [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("raw-u32"), int64_t{1285488688}), _x_th_74);
  [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("lbl"), ".Lr5a_c10nx"), _x_th_75);
  [[maybe_unused]] const auto _x_th_77 = al_cons(sexp(al_sym("add-i"), int64_t{3}, int64_t{3}, int64_t{8}), _x_th_76);
  [[maybe_unused]] const auto _x_th_78 = al_cons(sexp(al_sym("add-i"), int64_t{9}, int64_t{9}, int64_t{8}), _x_th_77);
  [[maybe_unused]] const auto _x_th_79 = al_cons(sexp(al_sym("add-i"), int64_t{10}, int64_t{10}, int64_t{8}), _x_th_78);
  [[maybe_unused]] const auto _x_th_80 = al_cons(sexp(al_sym("add-i"), int64_t{11}, int64_t{11}, int64_t{8}), _x_th_79);
  [[maybe_unused]] const auto _x_th_81 = al_cons(sexp(al_sym("sub-i"), int64_t{12}, int64_t{12}, int64_t{16}), _x_th_80);
  [[maybe_unused]] const auto _x_th_82 = al_cons(sexp(al_sym("cbnz"), int64_t{12}, ".Lr5a_c10lp"), _x_th_81);
  [[maybe_unused]] const auto _x_th_83 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{6}), _x_th_82);
  [[maybe_unused]] const auto _x_th_84 = al_cons(sexp(al_sym("b"), ".Lr5a_col_r"), _x_th_83);
  [[maybe_unused]] const auto _x_th_85 = al_cons(sexp(al_sym("lbl"), ".Lr5a_c9"), _x_th_84);
  [[maybe_unused]] const auto _x_th_86 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{3}), _x_th_85);
  [[maybe_unused]] const auto _x_th_87 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_c9ok"), _x_th_86);
  [[maybe_unused]] const auto _x_th_88 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{4}), _x_th_87);
  [[maybe_unused]] const auto _x_th_89 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_col_z"), _x_th_88);
  [[maybe_unused]] const auto _x_th_90 = al_cons(sexp(al_sym("lbl"), ".Lr5a_c9ok"), _x_th_89);
  [[maybe_unused]] const auto _x_th_91 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{4}, int64_t{4}, int64_t{63}), _x_th_90);
  [[maybe_unused]] const auto _x_th_92 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{6}, int64_t{60}, int64_t{59}), _x_th_91);
  [[maybe_unused]] const auto _x_th_93 = al_cons(sexp(al_sym("cbz"), int64_t{6}, ".Lr5a_col_z"), _x_th_92);
  [[maybe_unused]] const auto _x_th_94 = al_cons(sexp(al_sym("add-r"), int64_t{9}, int64_t{3}, int64_t{4}), _x_th_93);
  [[maybe_unused]] const auto _x_th_95 = al_cons(sexp(al_sym("mov-rr"), int64_t{12}, int64_t{6}), _x_th_94);
  [[maybe_unused]] const auto _x_th_96 = xa_r5a_dup_s4_full(int64_t{20}, int64_t{91881}, _x_th_95);
  [[maybe_unused]] const auto _x_th_97 = xa_r5a_dup_s4_full(int64_t{21}, int64_t{-22554}, _x_th_96);
  [[maybe_unused]] const auto _x_th_98 = xa_r5a_dup_s4_full(int64_t{22}, int64_t{-46802}, _x_th_97);
  [[maybe_unused]] const auto _x_th_99 = xa_r5a_dup_s4_full(int64_t{23}, int64_t{116130}, _x_th_98);
  [[maybe_unused]] const auto _x_th_100 = xa_r5a_dup_s4_full(int64_t{24}, int64_t{32768}, _x_th_99);
  [[maybe_unused]] const auto _x_th_101 = al_cons(sexp(al_sym("movz"), int64_t{14}, int64_t{128}, int64_t{0}), _x_th_100);
  [[maybe_unused]] const auto _x_th_102 = al_cons(xa_r4a_r2(int64_t{1308756992}, int64_t{26}, int64_t{14}), _x_th_101);
  [[maybe_unused]] const auto _x_th_103 = al_cons(sexp(al_sym("movz"), int64_t{14}, int64_t{255}, int64_t{0}), _x_th_102);
  [[maybe_unused]] const auto _x_th_104 = al_cons(xa_r4a_r2(int64_t{1308691456}, int64_t{19}, int64_t{14}), _x_th_103);
  [[maybe_unused]] const auto _x_th_105 = al_cons(sexp(al_sym("lbl"), ".Lr5a_c9lp"), _x_th_104);
  [[maybe_unused]] const auto _x_th_106 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{0}, int64_t{2}), _x_th_105);
  [[maybe_unused]] const auto _x_th_107 = al_cons(xa_r4a_r2(int64_t{1862837248}, int64_t{1}, int64_t{0}), _x_th_106);
  [[maybe_unused]] const auto _x_th_108 = al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{0}, int64_t{0}), _x_th_107);
  [[maybe_unused]] const auto _x_th_109 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{4}, int64_t{3}), _x_th_108);
  [[maybe_unused]] const auto _x_th_110 = al_cons(xa_r4a_r2(int64_t{1862837248}, int64_t{5}, int64_t{4}), _x_th_109);
  [[maybe_unused]] const auto _x_th_111 = al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{4}, int64_t{4}), _x_th_110);
  [[maybe_unused]] const auto _x_th_112 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{4}, int64_t{4}, int64_t{26}), _x_th_111);
  [[maybe_unused]] const auto _x_th_113 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{5}, int64_t{5}, int64_t{26}), _x_th_112);
  [[maybe_unused]] const auto _x_th_114 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{6}, int64_t{9}), _x_th_113);
  [[maybe_unused]] const auto _x_th_115 = al_cons(xa_r4a_r2(int64_t{1862837248}, int64_t{7}, int64_t{6}), _x_th_114);
  [[maybe_unused]] const auto _x_th_116 = al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{6}, int64_t{6}), _x_th_115);
  [[maybe_unused]] const auto _x_th_117 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{6}, int64_t{6}, int64_t{26}), _x_th_116);
  [[maybe_unused]] const auto _x_th_118 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{7}, int64_t{7}, int64_t{26}), _x_th_117);
  [[maybe_unused]] const auto _x_th_119 = xa_r5a_jpeg_ycc8(int64_t{0}, int64_t{4}, int64_t{6}, _x_th_118);
  [[maybe_unused]] const auto _x_th_120 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{16}, int64_t{28}), _x_th_119);
  [[maybe_unused]] const auto _x_th_121 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{17}, int64_t{29}), _x_th_120);
  [[maybe_unused]] const auto _x_th_122 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{18}, int64_t{30}), _x_th_121);
  [[maybe_unused]] const auto _x_th_123 = xa_r5a_jpeg_ycc8(int64_t{1}, int64_t{5}, int64_t{7}, _x_th_122);
  [[maybe_unused]] const auto _x_th_124 = al_cons(xa_r4a_r2(int64_t{1847666688}, int64_t{16}, int64_t{28}), _x_th_123);
  [[maybe_unused]] const auto _x_th_125 = al_cons(xa_r4a_r2(int64_t{1847666688}, int64_t{17}, int64_t{29}), _x_th_124);
  [[maybe_unused]] const auto _x_th_126 = al_cons(xa_r4a_r2(int64_t{1847666688}, int64_t{18}, int64_t{30}), _x_th_125);
  [[maybe_unused]] const auto _x_th_127 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{4}), _x_th_126);
  [[maybe_unused]] const auto _x_th_128 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_c9s4"), _x_th_127);
  [[maybe_unused]] const auto _x_th_129 = al_cons(sexp(al_sym("raw-u32"), int64_t{1285505072}), _x_th_128);
  [[maybe_unused]] const auto _x_th_130 = al_cons(sexp(al_sym("b"), ".Lr5a_c9nx"), _x_th_129);
  [[maybe_unused]] const auto _x_th_131 = al_cons(sexp(al_sym("lbl"), ".Lr5a_c9s4"), _x_th_130);
  [[maybe_unused]] const auto _x_th_132 = al_cons(sexp(al_sym("raw-u32"), int64_t{1285488688}), _x_th_131);
  [[maybe_unused]] const auto _x_th_133 = al_cons(sexp(al_sym("lbl"), ".Lr5a_c9nx"), _x_th_132);
  [[maybe_unused]] const auto _x_th_134 = al_cons(sexp(al_sym("sub-i"), int64_t{12}, int64_t{12}, int64_t{16}), _x_th_133);
  [[maybe_unused]] const auto _x_th_135 = al_cons(sexp(al_sym("cbnz"), int64_t{12}, ".Lr5a_c9lp"), _x_th_134);
  [[maybe_unused]] const auto _x_th_136 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{6}), _x_th_135);
  return al_cons(sexp(al_sym("b"), ".Lr5a_col_r"), _x_th_136);
}

/// Emit AArch64 NEON `flt 11 bpp=11` RGB24 -> 4:2:0 YCbCr strip pair (16px/iter, exact +1/+2 chroma bias).
/// Entry: x1=y0p, x2=s0p, x3=s1p, x4=rb, x5=bpp, x15=fbm>>12 (bits 0..3=cr, bits 4..27=pw_s).
// local
[[nodiscard]] AlVal xa_r5a_color_rgb420_onto(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5a_c11"), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{11}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_col_z"), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("ubfm"), int64_t{17}, int64_t{4}, int64_t{4}, int64_t{63}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ubfm"), int64_t{17}, int64_t{17}, int64_t{60}, int64_t{59}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("cbz"), int64_t{17}, ".Lr5a_col_z"), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{64}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{15}, int64_t{0}, int64_t{3}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("ubfm"), int64_t{8}, int64_t{15}, int64_t{4}, int64_t{27}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("add-r"), int64_t{9}, int64_t{1}, int64_t{8}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("mul"), int64_t{10}, int64_t{7}, int64_t{8}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("sub-r"), int64_t{10}, int64_t{1}, int64_t{10}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("mul"), int64_t{11}, int64_t{7}, int64_t{8}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("sub-r"), int64_t{10}, int64_t{10}, int64_t{11}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{10}, int64_t{10}, int64_t{8}, int64_t{4}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("ubfm"), int64_t{11}, int64_t{8}, int64_t{1}, int64_t{63}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("mul"), int64_t{11}, int64_t{7}, int64_t{11}), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("add-r"), int64_t{10}, int64_t{10}, int64_t{11}), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{11}, int64_t{10}, int64_t{8}, int64_t{2}), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = xa_r5a_hoist_rgb_ycc(_x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("mov-rr"), int64_t{12}, int64_t{17}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("lbl"), ".Lr5a_c11lp"), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("mov-rr"), int64_t{6}, int64_t{2}), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("raw-u32"), int64_t{1279279296}), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = xa_r5a_ycc_row8(nullptr, int64_t{16}, _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = xa_r5a_ycc_row8(true, int64_t{16}, _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("str-q"), int64_t{6}, int64_t{1}, int64_t{0}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("str-q"), int64_t{7}, int64_t{31}, int64_t{0}), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("mov-rr"), int64_t{6}, int64_t{3}), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("raw-u32"), int64_t{1279279296}), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = xa_r5a_ycc_row8(nullptr, int64_t{48}, _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = xa_r5a_ycc_row8(true, int64_t{48}, _x_th_32);
  [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("str-q"), int64_t{6}, int64_t{9}, int64_t{0}), _x_th_33);
  [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("str-q"), int64_t{7}, int64_t{31}, int64_t{32}), _x_th_34);
  [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("movz"), int64_t{13}, int64_t{0}, int64_t{0}), _x_th_35);
  [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("lbl"), ".Lr5a_c11c"), _x_th_36);
  [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("add-i"), int64_t{14}, int64_t{31}, int64_t{0}), _x_th_37);
  [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{14}, int64_t{14}, int64_t{13}, int64_t{1}), _x_th_38);
  [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("ldr-b"), int64_t{0}, int64_t{14}, int64_t{0}), _x_th_39);
  [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("ldr-b"), int64_t{15}, int64_t{14}, int64_t{1}), _x_th_40);
  [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{15}), _x_th_41);
  [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("ldr-b"), int64_t{15}, int64_t{14}, int64_t{32}), _x_th_42);
  [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{15}), _x_th_43);
  [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("ldr-b"), int64_t{15}, int64_t{14}, int64_t{33}), _x_th_44);
  [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{15}), _x_th_45);
  [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("ubfm"), int64_t{15}, int64_t{13}, int64_t{0}, int64_t{0}), _x_th_46);
  [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("add-i"), int64_t{15}, int64_t{15}, int64_t{1}), _x_th_47);
  [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{15}), _x_th_48);
  [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{2}, int64_t{63}), _x_th_49);
  [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("str-rb"), int64_t{0}, int64_t{10}, int64_t{13}, int64_t{0}), _x_th_50);
  [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("ldr-b"), int64_t{0}, int64_t{14}, int64_t{16}), _x_th_51);
  [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("ldr-b"), int64_t{15}, int64_t{14}, int64_t{17}), _x_th_52);
  [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{15}), _x_th_53);
  [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("ldr-b"), int64_t{15}, int64_t{14}, int64_t{48}), _x_th_54);
  [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{15}), _x_th_55);
  [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("ldr-b"), int64_t{15}, int64_t{14}, int64_t{49}), _x_th_56);
  [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{15}), _x_th_57);
  [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("ubfm"), int64_t{15}, int64_t{13}, int64_t{0}, int64_t{0}), _x_th_58);
  [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("add-i"), int64_t{15}, int64_t{15}, int64_t{1}), _x_th_59);
  [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{15}), _x_th_60);
  [[maybe_unused]] const auto _x_th_62 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{2}, int64_t{63}), _x_th_61);
  [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("str-rb"), int64_t{0}, int64_t{11}, int64_t{13}, int64_t{0}), _x_th_62);
  [[maybe_unused]] const auto _x_th_64 = al_cons(sexp(al_sym("add-i"), int64_t{13}, int64_t{13}, int64_t{1}), _x_th_63);
  [[maybe_unused]] const auto _x_th_65 = al_cons(sexp(al_sym("cmp-i"), int64_t{13}, int64_t{8}), _x_th_64);
  [[maybe_unused]] const auto _x_th_66 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_c11c"), _x_th_65);
  [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{16}), _x_th_66);
  [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("add-i"), int64_t{9}, int64_t{9}, int64_t{16}), _x_th_67);
  [[maybe_unused]] const auto _x_th_69 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{48}), _x_th_68);
  [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("add-i"), int64_t{3}, int64_t{3}, int64_t{48}), _x_th_69);
  [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("add-i"), int64_t{10}, int64_t{10}, int64_t{8}), _x_th_70);
  [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("add-i"), int64_t{11}, int64_t{11}, int64_t{8}), _x_th_71);
  [[maybe_unused]] const auto _x_th_73 = al_cons(sexp(al_sym("sub-i"), int64_t{12}, int64_t{12}, int64_t{16}), _x_th_72);
  [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("cbnz"), int64_t{12}, ".Lr5a_c11lp"), _x_th_73);
  [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{64}), _x_th_74);
  [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{17}), _x_th_75);
  return al_cons(sexp(al_sym("b"), ".Lr5a_col_r"), _x_th_76);
}

/// Helper: emit AArch64 block address & table setup for flt=16 modes 0..3 (4:2:0), 4 (4:4:4), 5 (4:2:2), 6 (Gray), 7..9 (4:4:4 1/2..1/8).
// local
[[nodiscard]] AlVal xa_r5a_jdec_blk_addr(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_lp"), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("ldr-x"), int64_t{1}, int64_t{31}, int64_t{512}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("ldr-x"), int64_t{7}, int64_t{31}, int64_t{616}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("ldr-x"), int64_t{9}, int64_t{31}, int64_t{744}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("cmp-i"), int64_t{9}, int64_t{4}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr5a_jdb_ext"), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{4}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr5a_jdb_c"), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("movz"), int64_t{10}, int64_t{4}, int64_t{0}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("sub-r"), int64_t{10}, int64_t{10}, int64_t{9}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("lslv"), int64_t{0}, int64_t{26}, int64_t{10}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{19}, int64_t{0}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("sub-i"), int64_t{10}, int64_t{10}, int64_t{1}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("movz"), int64_t{2}, int64_t{1}, int64_t{0}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("lslv"), int64_t{2}, int64_t{2}, int64_t{10}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("str-x"), int64_t{2}, int64_t{31}, int64_t{752}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("ubfm"), int64_t{2}, int64_t{7}, int64_t{0}, int64_t{0}), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("lslv"), int64_t{2}, int64_t{2}, int64_t{10}), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{2}), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{2}), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_jdb_y0"), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("lslv"), int64_t{2}, int64_t{1}, int64_t{10}), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{2}), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_y0"), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("str-x"), int64_t{6}, int64_t{31}, int64_t{632}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("str-x"), int64_t{1}, int64_t{31}, int64_t{640}), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("movz"), int64_t{2}, int64_t{0}, int64_t{0}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("str-x"), int64_t{2}, int64_t{31}, int64_t{624}), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("add-i12"), int64_t{2}, int64_t{21}, int64_t{4}), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("str-x"), int64_t{2}, int64_t{31}, int64_t{648}), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("str-x"), int64_t{21}, int64_t{31}, int64_t{656}), _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("add-i12"), int64_t{2}, int64_t{21}, int64_t{4}), _x_th_32);
  [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{512}), _x_th_33);
  [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("str-x"), int64_t{2}, int64_t{31}, int64_t{664}), _x_th_34);
  [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("b"), ".Lr5a_jdb_go"), _x_th_35);
  [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_ext"), _x_th_36);
  [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("cmp-i"), int64_t{9}, int64_t{5}), _x_th_37);
  [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jdb_m5"), _x_th_38);
  [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("movz"), int64_t{10}, int64_t{3}, int64_t{0}), _x_th_39);
  [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("cmp-i"), int64_t{9}, int64_t{7}), _x_th_40);
  [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_jdb_m4"), _x_th_41);
  [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("movz"), int64_t{10}, int64_t{9}, int64_t{0}), _x_th_42);
  [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("sub-r"), int64_t{10}, int64_t{10}, int64_t{9}), _x_th_43);
  [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_m4"), _x_th_44);
  [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("movz"), int64_t{2}, int64_t{1}, int64_t{0}), _x_th_45);
  [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("lslv"), int64_t{2}, int64_t{2}, int64_t{10}), _x_th_46);
  [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("str-x"), int64_t{2}, int64_t{31}, int64_t{752}), _x_th_47);
  [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("lslv"), int64_t{0}, int64_t{26}, int64_t{10}), _x_th_48);
  [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{19}, int64_t{0}), _x_th_49);
  [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("cbz"), int64_t{7}, ".Lr5a_jdb_y0"), _x_th_50);
  [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("lslv"), int64_t{2}, int64_t{1}, int64_t{10}), _x_th_51);
  [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{2}), _x_th_52);
  [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{1}), _x_th_53);
  [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jdb_m41"), _x_th_54);
  [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_55);
  [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_m41"), _x_th_56);
  [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}), _x_th_57);
  [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("add-i"), int64_t{7}, int64_t{7}, int64_t{3}), _x_th_58);
  [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("b"), ".Lr5a_jdb_c2"), _x_th_59);
  [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_m5"), _x_th_60);
  [[maybe_unused]] const auto _x_th_62 = al_cons(sexp(al_sym("movz"), int64_t{2}, int64_t{8}, int64_t{0}), _x_th_61);
  [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("str-x"), int64_t{2}, int64_t{31}, int64_t{752}), _x_th_62);
  [[maybe_unused]] const auto _x_th_64 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{2}), _x_th_63);
  [[maybe_unused]] const auto _x_th_65 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr5a_jdb_m5c"), _x_th_64);
  [[maybe_unused]] const auto _x_th_66 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{19}, int64_t{26}, int64_t{4}), _x_th_65);
  [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{6}, int64_t{7}, int64_t{3}), _x_th_66);
  [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("b"), ".Lr5a_jdb_y0"), _x_th_67);
  [[maybe_unused]] const auto _x_th_69 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_m5c"), _x_th_68);
  [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{19}, int64_t{26}, int64_t{3}), _x_th_69);
  [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{6}, int64_t{1}, int64_t{3}), _x_th_70);
  [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{2}), _x_th_71);
  [[maybe_unused]] const auto _x_th_73 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jdb_m51"), _x_th_72);
  [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{6}, int64_t{1}, int64_t{2}), _x_th_73);
  [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_m51"), _x_th_74);
  [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("ubfm"), int64_t{1}, int64_t{1}, int64_t{1}, int64_t{63}), _x_th_75);
  [[maybe_unused]] const auto _x_th_77 = al_cons(sexp(al_sym("add-i"), int64_t{7}, int64_t{7}, int64_t{2}), _x_th_76);
  [[maybe_unused]] const auto _x_th_78 = al_cons(sexp(al_sym("b"), ".Lr5a_jdb_c2"), _x_th_77);
  [[maybe_unused]] const auto _x_th_79 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_c"), _x_th_78);
  [[maybe_unused]] const auto _x_th_80 = al_cons(sexp(al_sym("cbnz"), int64_t{9}, ".Lr5a_jdb_cs"), _x_th_79);
  [[maybe_unused]] const auto _x_th_81 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{19}, int64_t{26}, int64_t{3}), _x_th_80);
  [[maybe_unused]] const auto _x_th_82 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{6}, int64_t{1}, int64_t{4}), _x_th_81);
  [[maybe_unused]] const auto _x_th_83 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{4}), _x_th_82);
  [[maybe_unused]] const auto _x_th_84 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jdb_cb"), _x_th_83);
  [[maybe_unused]] const auto _x_th_85 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{6}, int64_t{1}, int64_t{2}), _x_th_84);
  [[maybe_unused]] const auto _x_th_86 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_cb"), _x_th_85);
  [[maybe_unused]] const auto _x_th_87 = al_cons(sexp(al_sym("ubfm"), int64_t{1}, int64_t{1}, int64_t{1}, int64_t{63}), _x_th_86);
  [[maybe_unused]] const auto _x_th_88 = al_cons(sexp(al_sym("movz"), int64_t{2}, int64_t{8}, int64_t{0}), _x_th_87);
  [[maybe_unused]] const auto _x_th_89 = al_cons(sexp(al_sym("str-x"), int64_t{2}, int64_t{31}, int64_t{752}), _x_th_88);
  [[maybe_unused]] const auto _x_th_90 = al_cons(sexp(al_sym("b"), ".Lr5a_jdb_c2"), _x_th_89);
  [[maybe_unused]] const auto _x_th_91 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_cs"), _x_th_90);
  [[maybe_unused]] const auto _x_th_92 = al_cons(sexp(al_sym("movz"), int64_t{10}, int64_t{4}, int64_t{0}), _x_th_91);
  [[maybe_unused]] const auto _x_th_93 = al_cons(sexp(al_sym("sub-r"), int64_t{10}, int64_t{10}, int64_t{9}), _x_th_92);
  [[maybe_unused]] const auto _x_th_94 = al_cons(sexp(al_sym("lslv"), int64_t{0}, int64_t{26}, int64_t{10}), _x_th_93);
  [[maybe_unused]] const auto _x_th_95 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{19}, int64_t{0}), _x_th_94);
  [[maybe_unused]] const auto _x_th_96 = al_cons(sexp(al_sym("lslv"), int64_t{2}, int64_t{1}, int64_t{10}), _x_th_95);
  [[maybe_unused]] const auto _x_th_97 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{2}), _x_th_96);
  [[maybe_unused]] const auto _x_th_98 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{4}), _x_th_97);
  [[maybe_unused]] const auto _x_th_99 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jdb_cs1"), _x_th_98);
  [[maybe_unused]] const auto _x_th_100 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_99);
  [[maybe_unused]] const auto _x_th_101 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_cs1"), _x_th_100);
  [[maybe_unused]] const auto _x_th_102 = al_cons(sexp(al_sym("movz"), int64_t{2}, int64_t{1}, int64_t{0}), _x_th_101);
  [[maybe_unused]] const auto _x_th_103 = al_cons(sexp(al_sym("lslv"), int64_t{2}, int64_t{2}, int64_t{10}), _x_th_102);
  [[maybe_unused]] const auto _x_th_104 = al_cons(sexp(al_sym("str-x"), int64_t{2}, int64_t{31}, int64_t{752}), _x_th_103);
  [[maybe_unused]] const auto _x_th_105 = al_cons(sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{1}), _x_th_104);
  [[maybe_unused]] const auto _x_th_106 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_c2"), _x_th_105);
  [[maybe_unused]] const auto _x_th_107 = al_cons(sexp(al_sym("str-x"), int64_t{6}, int64_t{31}, int64_t{632}), _x_th_106);
  [[maybe_unused]] const auto _x_th_108 = al_cons(sexp(al_sym("str-x"), int64_t{1}, int64_t{31}, int64_t{640}), _x_th_107);
  [[maybe_unused]] const auto _x_th_109 = al_cons(sexp(al_sym("sub-i"), int64_t{7}, int64_t{7}, int64_t{3}), _x_th_108);
  [[maybe_unused]] const auto _x_th_110 = al_cons(sexp(al_sym("str-x"), int64_t{7}, int64_t{31}, int64_t{624}), _x_th_109);
  [[maybe_unused]] const auto _x_th_111 = al_cons(sexp(al_sym("add-i12"), int64_t{2}, int64_t{21}, int64_t{4}), _x_th_110);
  [[maybe_unused]] const auto _x_th_112 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{256}), _x_th_111);
  [[maybe_unused]] const auto _x_th_113 = al_cons(sexp(al_sym("str-x"), int64_t{2}, int64_t{31}, int64_t{648}), _x_th_112);
  [[maybe_unused]] const auto _x_th_114 = al_cons(sexp(al_sym("add-i12"), int64_t{2}, int64_t{21}, int64_t{2}), _x_th_113);
  [[maybe_unused]] const auto _x_th_115 = al_cons(sexp(al_sym("str-x"), int64_t{2}, int64_t{31}, int64_t{656}), _x_th_114);
  [[maybe_unused]] const auto _x_th_116 = al_cons(sexp(al_sym("add-i12"), int64_t{2}, int64_t{21}, int64_t{4}), _x_th_115);
  [[maybe_unused]] const auto _x_th_117 = al_cons(sexp(al_sym("add-i"), int64_t{2}, int64_t{2}, int64_t{1536}), _x_th_116);
  [[maybe_unused]] const auto _x_th_118 = al_cons(sexp(al_sym("str-x"), int64_t{2}, int64_t{31}, int64_t{664}), _x_th_117);
  return al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_go"), _x_th_118);
}

/// In-register 4x4 s32 NEON transpose: (va,vb,vc,vd) -> transposed in place using scratch (t0,t1,t2,t3).
// local
[[nodiscard]] AlVal xa_r5a_trn4x4(auto acc, auto a, auto b, auto c, auto d, auto t0, auto t1, auto t2, auto t3) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(xa_r4a_r3(int64_t{1317021696}, t0, a, b), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r3(int64_t{1317038080}, t1, a, b), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r4a_r3(int64_t{1317021696}, t2, c, d), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r4a_r3(int64_t{1317038080}, t3, c, d), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(xa_r4a_r3(int64_t{1321216000}, a, t0, t2), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(xa_r4a_r3(int64_t{1321216000}, b, t1, t3), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r4a_r3(int64_t{1321232384}, c, t0, t2), _x_th_7);
  return al_cons(xa_r4a_r3(int64_t{1321232384}, d, t1, t3), _x_th_8);
}

/// Load 4x4 s32 quadrant from [sp+src+0,32,64,96], transpose via NEON trn1/trn2, store to [sp+dst+0,32,64,96].
// local
[[nodiscard]] AlVal xa_r5a_trn_quad(auto acc, auto src, auto dst) {
  [[maybe_unused]] const auto _x_th_1 = xa_r5a_trn4x4(
    [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = acc;
      [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("ldr-q"), int64_t{0}, int64_t{31}, src), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("ldr-q"), int64_t{1}, int64_t{31}, (src + int64_t{32})), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("ldr-q"), int64_t{2}, int64_t{31}, (src + int64_t{64})), _x_th_3);
      return al_cons(al_list(al_sym("ldr-q"), int64_t{3}, int64_t{31}, (src + int64_t{96})), _x_th_4);
    }(),
    int64_t{0},
    int64_t{1},
    int64_t{2},
    int64_t{3},
    int64_t{4},
    int64_t{5},
    int64_t{6},
    int64_t{7}
  );
  [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("str-q"), int64_t{0}, int64_t{31}, dst), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("str-q"), int64_t{1}, int64_t{31}, (dst + int64_t{32})), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("str-q"), int64_t{2}, int64_t{31}, (dst + int64_t{64})), _x_th_3);
  return al_cons(al_list(al_sym("str-q"), int64_t{3}, int64_t{31}, (dst + int64_t{96})), _x_th_4);
}

/// Emit NEON 4-row clamp-and-store for 8x8 IDCT (rows from [sp+off] cols 0..3 & [sp+off+128] cols 4..7 -> [x0], stride x1).
// local
[[nodiscard]] AlVal xa_r5a_idct_st8_half(auto acc, auto off) {
  const auto a0 = xa_r5a_trn4x4(
    [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = acc;
      [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("ldr-q"), int64_t{0}, int64_t{31}, off), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("ldr-q"), int64_t{1}, int64_t{31}, (off + int64_t{32})), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("ldr-q"), int64_t{2}, int64_t{31}, (off + int64_t{64})), _x_th_3);
      return al_cons(al_list(al_sym("ldr-q"), int64_t{3}, int64_t{31}, (off + int64_t{96})), _x_th_4);
    }(),
    int64_t{0},
    int64_t{1},
    int64_t{2},
    int64_t{3},
    int64_t{4},
    int64_t{5},
    int64_t{6},
    int64_t{7}
  );
  const auto a1 = xa_r5a_trn4x4(
    [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = a0;
      [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("ldr-q"), int64_t{16}, int64_t{31}, (off + int64_t{128})), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("ldr-q"), int64_t{17}, int64_t{31}, (off + int64_t{160})), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("ldr-q"), int64_t{18}, int64_t{31}, (off + int64_t{192})), _x_th_3);
      return al_cons(al_list(al_sym("ldr-q"), int64_t{19}, int64_t{31}, (off + int64_t{224})), _x_th_4);
    }(),
    int64_t{16},
    int64_t{17},
    int64_t{18},
    int64_t{19},
    int64_t{4},
    int64_t{5},
    int64_t{6},
    int64_t{7}
  );
  const auto row = [=](auto a, auto lo, auto hi) -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a;
    [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("v-add"), al_sym("s4"), lo, lo, int64_t{27}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("v-add"), al_sym("s4"), hi, hi, int64_t{27}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r4a_r2(int64_t{241256448}, int64_t{20}, lo), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r4a_r2(int64_t{1314998272}, int64_t{20}, hi), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{20}, int64_t{20}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("str-d"), int64_t{20}, int64_t{0}, int64_t{0}), _x_th_6);
    return al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_7);
  };
  return row(row(row(row(a1, int64_t{0}, int64_t{16}), int64_t{1}, int64_t{17}), int64_t{2}, int64_t{18}), int64_t{3}, int64_t{19});
}

/// Emit NEON 4x4 IDCT clamp-and-store ([sp+0,32,64,96] -> [x0], stride x1, 4x str-s).
// local
[[nodiscard]] AlVal xa_r5a_idct_st4(auto acc) {
  const auto b0 = xa_r5a_trn4x4(
    [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = acc;
      [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("ldr-q"), int64_t{0}, int64_t{31}, int64_t{0}), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("ldr-q"), int64_t{1}, int64_t{31}, int64_t{32}), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("ldr-q"), int64_t{2}, int64_t{31}, int64_t{64}), _x_th_3);
      return al_cons(sexp(al_sym("ldr-q"), int64_t{3}, int64_t{31}, int64_t{96}), _x_th_4);
    }(),
    int64_t{0},
    int64_t{1},
    int64_t{2},
    int64_t{3},
    int64_t{4},
    int64_t{5},
    int64_t{6},
    int64_t{7}
  );
  const auto r4 = [=](auto a, auto vr) -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a;
    [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("v-add"), al_sym("s4"), vr, vr, int64_t{27}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r2(int64_t{241256448}, int64_t{20}, vr), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{20}, int64_t{20}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("raw-u32"), int64_t{3170893844LL}), _x_th_4);
    return al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_5);
  };
  return r4(r4(r4(r4(b0, int64_t{0}), int64_t{1}), int64_t{2}), int64_t{3});
}

/// Emit NEON 8x8 u8 block load - 128 + transpose into [sp+256..511] (replaces 64-iter scalar load loop in flt 15!).
// local
[[nodiscard]] AlVal xa_r5a_jenc_ld8x8_neon(auto acc) {
  const auto half = [=](auto a, auto dst0, auto dst4) -> AlVal {
    const auto a0 = [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = a;
      [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("ldr-d"), int64_t{0}, int64_t{6}, int64_t{0}), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{8}), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("ldr-d"), int64_t{1}, int64_t{6}, int64_t{0}), _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{8}), _x_th_4);
      [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ldr-d"), int64_t{2}, int64_t{6}, int64_t{0}), _x_th_5);
      [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{8}), _x_th_6);
      [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("ldr-d"), int64_t{3}, int64_t{6}, int64_t{0}), _x_th_7);
      [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{8}), _x_th_8);
      [[maybe_unused]] const auto _x_th_10 = al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{0}, int64_t{0}), _x_th_9);
      [[maybe_unused]] const auto _x_th_11 = al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{1}, int64_t{1}), _x_th_10);
      [[maybe_unused]] const auto _x_th_12 = al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{2}, int64_t{2}), _x_th_11);
      [[maybe_unused]] const auto _x_th_13 = al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{3}, int64_t{3}), _x_th_12);
      [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{0}, int64_t{0}, int64_t{26}), _x_th_13);
      [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{1}, int64_t{1}, int64_t{26}), _x_th_14);
      [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{2}, int64_t{2}, int64_t{26}), _x_th_15);
      [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{3}, int64_t{3}, int64_t{26}), _x_th_16);
      [[maybe_unused]] const auto _x_th_18 = al_cons(xa_r4a_r2(int64_t{1326490624}, int64_t{16}, int64_t{0}), _x_th_17);
      [[maybe_unused]] const auto _x_th_19 = al_cons(xa_r4a_r2(int64_t{1326490624}, int64_t{17}, int64_t{1}), _x_th_18);
      [[maybe_unused]] const auto _x_th_20 = al_cons(xa_r4a_r2(int64_t{1326490624}, int64_t{18}, int64_t{2}), _x_th_19);
      [[maybe_unused]] const auto _x_th_21 = al_cons(xa_r4a_r2(int64_t{1326490624}, int64_t{19}, int64_t{3}), _x_th_20);
      [[maybe_unused]] const auto _x_th_22 = al_cons(xa_r4a_r2(int64_t{252748800}, int64_t{0}, int64_t{0}), _x_th_21);
      [[maybe_unused]] const auto _x_th_23 = al_cons(xa_r4a_r2(int64_t{252748800}, int64_t{1}, int64_t{1}), _x_th_22);
      [[maybe_unused]] const auto _x_th_24 = al_cons(xa_r4a_r2(int64_t{252748800}, int64_t{2}, int64_t{2}), _x_th_23);
      return al_cons(xa_r4a_r2(int64_t{252748800}, int64_t{3}, int64_t{3}), _x_th_24);
    }();
    const auto a1 = xa_r5a_trn4x4(
      a0,
      int64_t{0},
      int64_t{1},
      int64_t{2},
      int64_t{3},
      int64_t{4},
      int64_t{5},
      int64_t{6},
      int64_t{7}
    );
    const auto a2 = xa_r5a_trn4x4(
      a1,
      int64_t{16},
      int64_t{17},
      int64_t{18},
      int64_t{19},
      int64_t{4},
      int64_t{5},
      int64_t{6},
      int64_t{7}
    );
    [[maybe_unused]] const auto _x_th_1 = a2;
    [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("str-q"), int64_t{0}, int64_t{31}, dst0), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("str-q"), int64_t{1}, int64_t{31}, (dst0 + int64_t{32})), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(al_list(al_sym("str-q"), int64_t{2}, int64_t{31}, (dst0 + int64_t{64})), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(al_list(al_sym("str-q"), int64_t{3}, int64_t{31}, (dst0 + int64_t{96})), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(al_list(al_sym("str-q"), int64_t{16}, int64_t{31}, dst4), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(al_sym("str-q"), int64_t{17}, int64_t{31}, (dst4 + int64_t{32})), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(al_list(al_sym("str-q"), int64_t{18}, int64_t{31}, (dst4 + int64_t{64})), _x_th_7);
    return al_cons(al_list(al_sym("str-q"), int64_t{19}, int64_t{31}, (dst4 + int64_t{96})), _x_th_8);
  };
  return half(half([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("movz"), int64_t{10}, int64_t{128}, int64_t{0}), _x_th_1);
    return al_cons(xa_r4a_r2(int64_t{1308756992}, int64_t{26}, int64_t{10}), _x_th_2);
  }(), int64_t{256}, int64_t{384}), int64_t{272}, int64_t{400});
}

/// Emit AArch64 NEON `flt 16` Baseline JPEG MCU-row decoder (modes 0..3=4:2:0, 4=4:4:4, 5=4:2:2, 6=Gray, 7..9=4:4:4 scaled).
// local
[[nodiscard]] AlVal xa_r5a_jdec_row_onto(auto acc) {
  const auto a0 = xa_r5a_jdec_blk_addr(
    [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = acc;
      [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdec_row"), _x_th_1);
      [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{768}), _x_th_2);
      [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("str-x"), int64_t{19}, int64_t{31}, int64_t{680}), _x_th_3);
      [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("str-x"), int64_t{20}, int64_t{31}, int64_t{688}), _x_th_4);
      [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("str-x"), int64_t{21}, int64_t{31}, int64_t{696}), _x_th_5);
      [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("str-x"), int64_t{22}, int64_t{31}, int64_t{704}), _x_th_6);
      [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("str-x"), int64_t{23}, int64_t{31}, int64_t{712}), _x_th_7);
      [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("str-x"), int64_t{24}, int64_t{31}, int64_t{720}), _x_th_8);
      [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("str-x"), int64_t{25}, int64_t{31}, int64_t{728}), _x_th_9);
      [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("str-x"), int64_t{26}, int64_t{31}, int64_t{736}), _x_th_10);
      [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("mov-rr"), int64_t{19}, int64_t{1}), _x_th_11);
      [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("mov-rr"), int64_t{20}, int64_t{2}), _x_th_12);
      [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("mov-rr"), int64_t{21}, int64_t{3}), _x_th_13);
      [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{15}, int64_t{0}, int64_t{3}), _x_th_14);
      [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{744}), _x_th_15);
      [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{15}, int64_t{4}, int64_t{27}), _x_th_16);
      [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{512}), _x_th_17);
      [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{15}, int64_t{28}, int64_t{51}), _x_th_18);
      [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{520}), _x_th_19);
      [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("add-r"), int64_t{8}, int64_t{19}, int64_t{4}), _x_th_20);
      [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("str-x"), int64_t{8}, int64_t{31}, int64_t{528}), _x_th_21);
      [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("ldr-x"), int64_t{22}, int64_t{8}, int64_t{0}), _x_th_22);
      [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("add-r"), int64_t{22}, int64_t{20}, int64_t{22}), _x_th_23);
      [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("ldr-x"), int64_t{24}, int64_t{8}, int64_t{8}), _x_th_24);
      [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("ldr-x"), int64_t{25}, int64_t{8}, int64_t{16}), _x_th_25);
      [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("cbnz"), int64_t{25}, ".Lr5a_jdi_sh"), _x_th_26);
      [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("movz"), int64_t{24}, int64_t{0}, int64_t{0}), _x_th_27);
      [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("b"), ".Lr5a_jdi_dn"), _x_th_28);
      [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdi_sh"), _x_th_29);
      [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("movz"), int64_t{1}, int64_t{64}, int64_t{0}), _x_th_30);
      [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("sub-r"), int64_t{1}, int64_t{1}, int64_t{25}), _x_th_31);
      [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("lslv"), int64_t{24}, int64_t{24}, int64_t{1}), _x_th_32);
      [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdi_dn"), _x_th_33);
      [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{8}, int64_t{24}), _x_th_34);
      [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{592}), _x_th_35);
      [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{8}, int64_t{32}), _x_th_36);
      [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{600}), _x_th_37);
      [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{8}, int64_t{40}), _x_th_38);
      [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{608}), _x_th_39);
      [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{8}, int64_t{56}), _x_th_40);
      [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{20}, int64_t{0}), _x_th_41);
      [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{536}), _x_th_42);
      [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("sub-i"), int64_t{23}, int64_t{0}, int64_t{4}), _x_th_43);
      [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("movz"), int64_t{26}, int64_t{0}, int64_t{0}), _x_th_44);
      [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdm_lp"), _x_th_45);
      [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("ldr-x"), int64_t{1}, int64_t{31}, int64_t{520}), _x_th_46);
      [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("cmp-r"), int64_t{26}, int64_t{1}), _x_th_47);
      [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr5a_jd_ok"), _x_th_48);
      [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("str-x"), int64_t{22}, int64_t{31}, int64_t{544}), _x_th_49);
      [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("str-x"), int64_t{24}, int64_t{31}, int64_t{552}), _x_th_50);
      [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("str-x"), int64_t{25}, int64_t{31}, int64_t{560}), _x_th_51);
      [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{592}), _x_th_52);
      [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{568}), _x_th_53);
      [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{600}), _x_th_54);
      [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{576}), _x_th_55);
      [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{608}), _x_th_56);
      [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{584}), _x_th_57);
      [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_58);
      return al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{616}), _x_th_59);
    }()
  );
  const auto a1 = xa_r5a_jdec_huff(a0);
  const auto a2 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a1;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("cbnz"), int64_t{17}, ".Lr5a_jdi_fl"), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{672}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{4}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("sbfm"), int64_t{0}, int64_t{0}, int64_t{3}, int64_t{63}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{128}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("bcond"), "ge", ".Lr5a_jdc_lo"), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdc_lo"), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{255}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("bcond"), "le", ".Lr5a_jdc_hi"), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{255}, int64_t{0}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdc_hi"), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(xa_r4a_r2(int64_t{1308691456}, int64_t{0}, int64_t{0}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("ldr-x"), int64_t{6}, int64_t{31}, int64_t{632}), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("ldr-x"), int64_t{1}, int64_t{31}, int64_t{640}), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("ldr-x"), int64_t{7}, int64_t{31}, int64_t{752}), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{1}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_jdc_s2"), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("str-b"), int64_t{0}, int64_t{6}, int64_t{0}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("b"), ".Lr5a_jdb_nx"), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdc_s2"), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{8}), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jdc_st"), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("orr-r-lsl"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{8}), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{2}), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_jdc_s4"), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("str-h"), int64_t{0}, int64_t{6}, int64_t{0}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("str-h"), int64_t{0}, int64_t{6}, int64_t{0}), _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("b"), ".Lr5a_jdb_nx"), _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdc_s4"), _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("orr-r-lsl"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{16}), _x_th_33);
    [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("str-w"), int64_t{0}, int64_t{6}, int64_t{0}), _x_th_34);
    [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_35);
    [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("str-w"), int64_t{0}, int64_t{6}, int64_t{0}), _x_th_36);
    [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_37);
    [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("str-w"), int64_t{0}, int64_t{6}, int64_t{0}), _x_th_38);
    [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_39);
    [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("str-w"), int64_t{0}, int64_t{6}, int64_t{0}), _x_th_40);
    [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("b"), ".Lr5a_jdb_nx"), _x_th_41);
    [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdc_st"), _x_th_42);
    [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("str-d"), int64_t{0}, int64_t{6}, int64_t{0}), _x_th_43);
    [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_44);
    [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("sub-i"), int64_t{7}, int64_t{7}, int64_t{1}), _x_th_45);
    [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("cbnz"), int64_t{7}, ".Lr5a_jdc_st"), _x_th_46);
    [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("b"), ".Lr5a_jdb_nx"), _x_th_47);
    [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdi_fl"), _x_th_48);
    [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{672}), _x_th_49);
    [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("add-i"), int64_t{11}, int64_t{0}, int64_t{1024}), _x_th_50);
    [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("cmp-i"), int64_t{11}, int64_t{2047}), _x_th_51);
    [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("bcond"), "hi", ".Lr5a_jd_rb"), _x_th_52);
    [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("ldr-x"), int64_t{7}, int64_t{31}, int64_t{752}), _x_th_53);
    [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{4}), _x_th_54);
    [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jdi_4"), _x_th_55);
    [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{2}), _x_th_56);
    return al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jdi_2"), _x_th_57);
  }();
  const auto a3 = xa_r5a_idct2_pass_onto(
    [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = xa_r5a_idct4_pass_onto(
        [&]() -> AlVal {
          [[maybe_unused]] const auto _x_th_1 = xa_r5a_idct_pass_onto(
            a2,
            ".Lr5a_jip1",
            int64_t{256},
            int64_t{0},
            int64_t{1024},
            int64_t{11}
          );
          [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("b"), ".Lr5a_jitr0"), _x_th_1);
          return al_cons(sexp(al_sym("lbl"), ".Lr5a_jdi_4"), _x_th_2);
        }(),
        ".Lr5a_j4p1",
        int64_t{32},
        int64_t{2048},
        int64_t{12}
      );
      [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("b"), ".Lr5a_jitr0"), _x_th_1);
      return al_cons(sexp(al_sym("lbl"), ".Lr5a_jdi_2"), _x_th_2);
    }(),
    ".Lr5a_j2p1",
    int64_t{32},
    int64_t{4096},
    int64_t{13}
  );
  const auto a4 = xa_r5a_trn_quad(
    xa_r5a_trn_quad(
      [&]() -> AlVal {
        [[maybe_unused]] const auto _x_th_1 = xa_r5a_trn_quad(
          xa_r5a_trn_quad(
            [&]() -> AlVal {
              [[maybe_unused]] const auto _x_th_1 = a3;
              [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jitr0"), _x_th_1);
              return al_cons(sexp(al_sym("ldr-x"), int64_t{14}, int64_t{31}, int64_t{752}), _x_th_2);
            }(),
            int64_t{0},
            int64_t{256}
          ),
          int64_t{16},
          int64_t{384}
        );
        [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("cmp-i"), int64_t{14}, int64_t{4}), _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jdi_4b"), _x_th_2);
        [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("cmp-i"), int64_t{14}, int64_t{2}), _x_th_3);
        return al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jdi_2b"), _x_th_4);
      }(),
      int64_t{128},
      int64_t{272}
    ),
    int64_t{144},
    int64_t{400}
  );
  const auto a5 = xa_r5a_idct2_pass_onto(
    [&]() -> AlVal {
      [[maybe_unused]] const auto _x_th_1 = xa_r5a_idct4_pass_onto(
        [&]() -> AlVal {
          [[maybe_unused]] const auto _x_th_1 = xa_r5a_idct_pass_onto(
            a4,
            ".Lr5a_jip2",
            int64_t{256},
            int64_t{0},
            int64_t{131072},
            int64_t{18}
          );
          [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("b"), ".Lr5a_jist0"), _x_th_1);
          return al_cons(sexp(al_sym("lbl"), ".Lr5a_jdi_4b"), _x_th_2);
        }(),
        ".Lr5a_j4p2",
        int64_t{16},
        int64_t{262144},
        int64_t{19}
      );
      [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("b"), ".Lr5a_jist0"), _x_th_1);
      return al_cons(sexp(al_sym("lbl"), ".Lr5a_jdi_2b"), _x_th_2);
    }(),
    ".Lr5a_j2p2",
    int64_t{16},
    int64_t{524288},
    int64_t{20}
  );
  [[maybe_unused]] const auto _x_th_1 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = xa_r5a_idct_st8_half(
      xa_r5a_idct_st8_half(
        [&]() -> AlVal {
          [[maybe_unused]] const auto _x_th_1 = a5;
          [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jist0"), _x_th_1);
          [[maybe_unused]] const auto _x_th_3 = xa_r5a_dup_s4(int64_t{27}, int64_t{128}, _x_th_2);
          [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{632}), _x_th_3);
          [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("ldr-x"), int64_t{1}, int64_t{31}, int64_t{640}), _x_th_4);
          [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ldr-x"), int64_t{14}, int64_t{31}, int64_t{752}), _x_th_5);
          [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("cmp-i"), int64_t{14}, int64_t{4}), _x_th_6);
          [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jist4"), _x_th_7);
          [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("cmp-i"), int64_t{14}, int64_t{2}), _x_th_8);
          return al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jist2"), _x_th_9);
        }(),
        int64_t{0}
      ),
      int64_t{16}
    );
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("b"), ".Lr5a_jdb_nx"), _x_th_1);
    return al_cons(sexp(al_sym("lbl"), ".Lr5a_jist4"), _x_th_2);
  }();
  [[maybe_unused]] const auto _x_th_2 = xa_r5a_idct_st4(_x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("b"), ".Lr5a_jdb_nx"), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jist2"), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("ldr-q"), int64_t{0}, int64_t{31}, int64_t{0}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ldr-q"), int64_t{1}, int64_t{31}, int64_t{32}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(xa_r4a_r3(int64_t{1317021696}, int64_t{2}, int64_t{0}, int64_t{1}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(xa_r4a_r3(int64_t{1317038080}, int64_t{3}, int64_t{0}, int64_t{1}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{2}, int64_t{2}, int64_t{27}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{3}, int64_t{3}, int64_t{27}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(xa_r4a_r2(int64_t{241256448}, int64_t{20}, int64_t{2}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(xa_r4a_r2(int64_t{1314998272}, int64_t{20}, int64_t{3}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{20}, int64_t{20}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("str-d"), int64_t{20}, int64_t{31}, int64_t{0}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("ldr-h"), int64_t{10}, int64_t{31}, int64_t{0}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("str-h"), int64_t{10}, int64_t{0}, int64_t{0}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("ldr-h"), int64_t{10}, int64_t{31}, int64_t{4}), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("str-h"), int64_t{10}, int64_t{0}, int64_t{0}), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_nx"), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("ldr-x"), int64_t{9}, int64_t{31}, int64_t{744}), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{6}, int64_t{0}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("cmp-i"), int64_t{9}, int64_t{4}), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_jdb_n2"), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{3}, int64_t{0}), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("cmp-i"), int64_t{9}, int64_t{5}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_jdb_n1"), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{4}, int64_t{0}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("b"), ".Lr5a_jdb_n2"), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_n1"), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("cmp-i"), int64_t{9}, int64_t{6}), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_jdb_n2"), _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}), _x_th_32);
  [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdb_n2"), _x_th_33);
  [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("ldr-x"), int64_t{7}, int64_t{31}, int64_t{616}), _x_th_34);
  [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("add-i"), int64_t{7}, int64_t{7}, int64_t{1}), _x_th_35);
  [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("str-x"), int64_t{7}, int64_t{31}, int64_t{616}), _x_th_36);
  [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("cmp-r"), int64_t{7}, int64_t{0}), _x_th_37);
  [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_jdb_lp"), _x_th_38);
  [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("add-i"), int64_t{26}, int64_t{26}, int64_t{1}), _x_th_39);
  [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("b"), ".Lr5a_jdm_lp"), _x_th_40);
  [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jd_rb"), _x_th_41);
  [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("ldr-x"), int64_t{22}, int64_t{31}, int64_t{544}), _x_th_42);
  [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("ldr-x"), int64_t{24}, int64_t{31}, int64_t{552}), _x_th_43);
  [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("ldr-x"), int64_t{25}, int64_t{31}, int64_t{560}), _x_th_44);
  [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{568}), _x_th_45);
  [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{592}), _x_th_46);
  [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{576}), _x_th_47);
  [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{600}), _x_th_48);
  [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{584}), _x_th_49);
  [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{608}), _x_th_50);
  [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("movz"), int64_t{7}, int64_t{1}, int64_t{0}), _x_th_51);
  [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("b"), ".Lr5a_jd_fn"), _x_th_52);
  [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jd_ok"), _x_th_53);
  [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("movz"), int64_t{7}, int64_t{0}, int64_t{0}), _x_th_54);
  [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jd_fn"), _x_th_55);
  [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("cbnz"), int64_t{25}, ".Lr5a_jdo_sh"), _x_th_56);
  [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("movz"), int64_t{24}, int64_t{0}, int64_t{0}), _x_th_57);
  [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("b"), ".Lr5a_jdo_dn"), _x_th_58);
  [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdo_sh"), _x_th_59);
  [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("movz"), int64_t{1}, int64_t{64}, int64_t{0}), _x_th_60);
  [[maybe_unused]] const auto _x_th_62 = al_cons(sexp(al_sym("sub-r"), int64_t{1}, int64_t{1}, int64_t{25}), _x_th_61);
  [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("lsrv"), int64_t{24}, int64_t{24}, int64_t{1}), _x_th_62);
  [[maybe_unused]] const auto _x_th_64 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jdo_dn"), _x_th_63);
  [[maybe_unused]] const auto _x_th_65 = al_cons(sexp(al_sym("ldr-x"), int64_t{8}, int64_t{31}, int64_t{528}), _x_th_64);
  [[maybe_unused]] const auto _x_th_66 = al_cons(sexp(al_sym("sub-r"), int64_t{22}, int64_t{22}, int64_t{20}), _x_th_65);
  [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("str-x"), int64_t{22}, int64_t{8}, int64_t{0}), _x_th_66);
  [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("str-x"), int64_t{24}, int64_t{8}, int64_t{8}), _x_th_67);
  [[maybe_unused]] const auto _x_th_69 = al_cons(sexp(al_sym("str-x"), int64_t{25}, int64_t{8}, int64_t{16}), _x_th_68);
  [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{592}), _x_th_69);
  [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{8}, int64_t{24}), _x_th_70);
  [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{600}), _x_th_71);
  [[maybe_unused]] const auto _x_th_73 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{8}, int64_t{32}), _x_th_72);
  [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{608}), _x_th_73);
  [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{8}, int64_t{40}), _x_th_74);
  [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("str-x"), int64_t{26}, int64_t{8}, int64_t{48}), _x_th_75);
  [[maybe_unused]] const auto _x_th_77 = al_cons(sexp(al_sym("str-x"), int64_t{7}, int64_t{8}, int64_t{56}), _x_th_76);
  [[maybe_unused]] const auto _x_th_78 = al_cons(sexp(al_sym("ldr-x"), int64_t{19}, int64_t{31}, int64_t{680}), _x_th_77);
  [[maybe_unused]] const auto _x_th_79 = al_cons(sexp(al_sym("ldr-x"), int64_t{20}, int64_t{31}, int64_t{688}), _x_th_78);
  [[maybe_unused]] const auto _x_th_80 = al_cons(sexp(al_sym("ldr-x"), int64_t{21}, int64_t{31}, int64_t{696}), _x_th_79);
  [[maybe_unused]] const auto _x_th_81 = al_cons(sexp(al_sym("ldr-x"), int64_t{22}, int64_t{31}, int64_t{704}), _x_th_80);
  [[maybe_unused]] const auto _x_th_82 = al_cons(sexp(al_sym("ldr-x"), int64_t{23}, int64_t{31}, int64_t{712}), _x_th_81);
  [[maybe_unused]] const auto _x_th_83 = al_cons(sexp(al_sym("ldr-x"), int64_t{24}, int64_t{31}, int64_t{720}), _x_th_82);
  [[maybe_unused]] const auto _x_th_84 = al_cons(sexp(al_sym("ldr-x"), int64_t{25}, int64_t{31}, int64_t{728}), _x_th_83);
  [[maybe_unused]] const auto _x_th_85 = al_cons(sexp(al_sym("ldr-x"), int64_t{26}, int64_t{31}, int64_t{736}), _x_th_84);
  [[maybe_unused]] const auto _x_th_86 = al_cons(sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{768}), _x_th_85);
  [[maybe_unused]] const auto _x_th_87 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}), _x_th_86);
  return al_cons(sexp(al_sym("b"), ".Lr5a_jd_r"), _x_th_87);
}

/// Emit inline NEON 16x16 RGB24 -> 384B L1 stack [sp+640..1023] (Y[256]|Cb[64]|Cr[64]) for flt 15 mode=11.
// local
[[nodiscard]] AlVal xa_r5a_jenc_rgb16(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = xa_r5a_hoist_rgb_ycc(_x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{26}, int64_t{26}, int64_t{1}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{20}, int64_t{6}, int64_t{4}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("ldr-x"), int64_t{8}, int64_t{31}, int64_t{1032}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("add-i"), int64_t{9}, int64_t{31}, int64_t{640}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("add-i"), int64_t{10}, int64_t{31}, int64_t{896}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("add-i"), int64_t{11}, int64_t{31}, int64_t{960}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("movz"), int64_t{12}, int64_t{8}, int64_t{0}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("lbl"), ".Lr5a_r16lp"), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("raw-u32"), int64_t{1279279296}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = xa_r5a_ycc_row8(nullptr, int64_t{16}, _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = xa_r5a_ycc_row8(true, int64_t{16}, _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("str-q"), int64_t{6}, int64_t{9}, int64_t{0}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("str-q"), int64_t{7}, int64_t{31}, int64_t{0}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{8}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("raw-u32"), int64_t{1279279296}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = xa_r5a_ycc_row8(nullptr, int64_t{48}, _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = xa_r5a_ycc_row8(true, int64_t{48}, _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("str-q"), int64_t{6}, int64_t{9}, int64_t{16}), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("str-q"), int64_t{7}, int64_t{31}, int64_t{32}), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{8}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("add-i"), int64_t{9}, int64_t{9}, int64_t{32}), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("movz"), int64_t{13}, int64_t{0}, int64_t{0}), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("lbl"), ".Lr5a_r16c"), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("add-i"), int64_t{14}, int64_t{31}, int64_t{0}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{14}, int64_t{14}, int64_t{13}, int64_t{1}), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("ldr-b"), int64_t{0}, int64_t{14}, int64_t{0}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("ldr-b"), int64_t{1}, int64_t{14}, int64_t{1}), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("ldr-b"), int64_t{1}, int64_t{14}, int64_t{32}), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("ldr-b"), int64_t{1}, int64_t{14}, int64_t{33}), _x_th_32);
  [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_33);
  [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("ubfm"), int64_t{1}, int64_t{13}, int64_t{0}, int64_t{0}), _x_th_34);
  [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{1}), _x_th_35);
  [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_36);
  [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{2}, int64_t{63}), _x_th_37);
  [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("str-rb"), int64_t{0}, int64_t{10}, int64_t{13}, int64_t{0}), _x_th_38);
  [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("ldr-b"), int64_t{0}, int64_t{14}, int64_t{16}), _x_th_39);
  [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("ldr-b"), int64_t{1}, int64_t{14}, int64_t{17}), _x_th_40);
  [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_41);
  [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("ldr-b"), int64_t{1}, int64_t{14}, int64_t{48}), _x_th_42);
  [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_43);
  [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("ldr-b"), int64_t{1}, int64_t{14}, int64_t{49}), _x_th_44);
  [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_45);
  [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("ubfm"), int64_t{1}, int64_t{13}, int64_t{0}, int64_t{0}), _x_th_46);
  [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("add-i"), int64_t{1}, int64_t{1}, int64_t{1}), _x_th_47);
  [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("add-r"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_48);
  [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{2}, int64_t{63}), _x_th_49);
  [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("str-rb"), int64_t{0}, int64_t{11}, int64_t{13}, int64_t{0}), _x_th_50);
  [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("add-i"), int64_t{13}, int64_t{13}, int64_t{1}), _x_th_51);
  [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("cmp-i"), int64_t{13}, int64_t{8}), _x_th_52);
  [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_r16c"), _x_th_53);
  [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("add-i"), int64_t{10}, int64_t{10}, int64_t{8}), _x_th_54);
  [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("add-i"), int64_t{11}, int64_t{11}, int64_t{8}), _x_th_55);
  [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("sub-i"), int64_t{12}, int64_t{12}, int64_t{1}), _x_th_56);
  [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("cbnz"), int64_t{12}, ".Lr5a_r16lp"), _x_th_57);
  return al_cons(sexp(al_sym("b"), ".Lr5a_je_nrgb"), _x_th_58);
}

/// Emit inline NEON 8x8 RGB24 -> 192B L1 stack [sp+640..831] (Y[64]|Cb[64]|Cr[64]) for flt 15 mode=13 (exact 24B/row ld3!).
// local
[[nodiscard]] AlVal xa_r5a_jenc_rgb8(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5a_je_rgb8"), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = xa_r5a_hoist_rgb_ycc(_x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{26}, int64_t{26}, int64_t{1}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{20}, int64_t{6}, int64_t{3}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ldr-x"), int64_t{8}, int64_t{31}, int64_t{1032}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("add-i"), int64_t{9}, int64_t{31}, int64_t{640}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("add-i"), int64_t{10}, int64_t{31}, int64_t{704}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("add-i"), int64_t{11}, int64_t{31}, int64_t{768}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("movz"), int64_t{12}, int64_t{8}, int64_t{0}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("lbl"), ".Lr5a_r8lp"), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("raw-u32"), int64_t{205537472}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{3}, int64_t{0}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{4}, int64_t{1}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{5}, int64_t{2}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = xa_r5a_ycc4_half(nullptr, _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = xa_r5a_ycc4_half(true, _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{6}, int64_t{28}), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("str-d"), int64_t{6}, int64_t{9}, int64_t{0}), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{7}, int64_t{29}), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("str-d"), int64_t{7}, int64_t{10}, int64_t{0}), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{3}, int64_t{30}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("str-d"), int64_t{3}, int64_t{11}, int64_t{0}), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{8}), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("add-i"), int64_t{9}, int64_t{9}, int64_t{8}), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("add-i"), int64_t{10}, int64_t{10}, int64_t{8}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("add-i"), int64_t{11}, int64_t{11}, int64_t{8}), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("sub-i"), int64_t{12}, int64_t{12}, int64_t{1}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("cbnz"), int64_t{12}, ".Lr5a_r8lp"), _x_th_28);
  return al_cons(sexp(al_sym("b"), ".Lr5a_je_nrgb"), _x_th_29);
}

/// Emit 4-wide NEON quantization + early-exit zigzag scatter for 64 FDCT s32 coeffs at [sp+0..255] -> [sp+512..639] + x27.
// local
[[nodiscard]] AlVal xa_r5a_jenc_quant_neon(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{1064}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("mov-rr"), int64_t{10}, int64_t{21}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("cbz"), int64_t{0}, ".Lr5a_jeq_y"), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("add-i"), int64_t{10}, int64_t{10}, int64_t{384}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeq_y"), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("add-i"), int64_t{8}, int64_t{21}, int64_t{1600}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("add-i"), int64_t{9}, int64_t{31}, int64_t{512}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("add-i"), int64_t{7}, int64_t{31}, int64_t{0}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("movz"), int64_t{15}, int64_t{1}, int64_t{0}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("movz"), int64_t{27}, int64_t{0}, int64_t{0}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{0}, int64_t{0}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeq_lp"), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("ldr-q"), int64_t{0}, int64_t{7}, int64_t{0}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{11}, int64_t{10}, int64_t{6}, int64_t{1}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("ldr-d"), int64_t{2}, int64_t{11}, int64_t{0}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("ldr-d"), int64_t{3}, int64_t{11}, int64_t{128}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("ldr-d"), int64_t{4}, int64_t{11}, int64_t{256}), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(xa_r4a_r2(int64_t{789619712}, int64_t{2}, int64_t{2}), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(xa_r4a_r2(int64_t{789619712}, int64_t{3}, int64_t{3}), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(xa_r4a_r2(int64_t{789619712}, int64_t{4}, int64_t{4}), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("v-sshr"), al_sym("s4"), int64_t{5}, int64_t{0}, int64_t{31}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("v-eor"), al_sym("b16"), int64_t{1}, int64_t{0}, int64_t{5}), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{1}, int64_t{1}, int64_t{5}), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("v-add"), al_sym("s4"), int64_t{1}, int64_t{1}, int64_t{2}), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("v-ushr"), al_sym("s4"), int64_t{1}, int64_t{1}, int64_t{1}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("v-mul"), al_sym("s4"), int64_t{1}, int64_t{1}, int64_t{3}), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("v-ushr"), al_sym("s4"), int64_t{1}, int64_t{1}, int64_t{16}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("v-mul"), al_sym("s4"), int64_t{1}, int64_t{1}, int64_t{4}), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("v-ushr"), al_sym("s4"), int64_t{1}, int64_t{1}, int64_t{16}), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("v-eor"), al_sym("b16"), int64_t{1}, int64_t{1}, int64_t{5}), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("v-sub"), al_sym("s4"), int64_t{1}, int64_t{1}, int64_t{5}), _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = al_cons(xa_r4a_r2(int64_t{241248256}, int64_t{1}, int64_t{1}), _x_th_32);
  [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("fmov-xd"), int64_t{0}, int64_t{1}), _x_th_33);
  [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("cbz"), int64_t{0}, ".Lr5a_jeq_nx"), _x_th_34);
  [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("mov-rr"), int64_t{11}, int64_t{6}), _x_th_35);
  [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeq_sc"), _x_th_36);
  [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("ubfm"), int64_t{1}, int64_t{0}, int64_t{0}, int64_t{15}), _x_th_37);
  [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("cbz"), int64_t{1}, ".Lr5a_jeq_sn"), _x_th_38);
  [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("ldr-rb"), int64_t{12}, int64_t{8}, int64_t{11}, int64_t{0}), _x_th_39);
  [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("str-rh"), int64_t{1}, int64_t{9}, int64_t{12}, int64_t{1}), _x_th_40);
  [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("lslv"), int64_t{14}, int64_t{15}, int64_t{12}), _x_th_41);
  [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("orr-r"), int64_t{27}, int64_t{27}, int64_t{14}), _x_th_42);
  [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeq_sn"), _x_th_43);
  [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{16}, int64_t{63}), _x_th_44);
  [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("add-i"), int64_t{11}, int64_t{11}, int64_t{1}), _x_th_45);
  [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("cbnz"), int64_t{0}, ".Lr5a_jeq_sc"), _x_th_46);
  [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeq_nx"), _x_th_47);
  [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("add-i"), int64_t{7}, int64_t{7}, int64_t{16}), _x_th_48);
  [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{6}, int64_t{4}), _x_th_49);
  [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("cmp-i"), int64_t{6}, int64_t{64}), _x_th_50);
  return al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_jeq_lp"), _x_th_51);
}

/// Emit AArch64 Pass-1 Opt-Huffman u32 tokens + histogram increments (modes 4/5/15) with branchless sign-magnitude.
// local
[[nodiscard]] AlVal xa_r5a_jenc_tok(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5a_je_tok"), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("add-i"), int64_t{12}, int64_t{19}, int64_t{64}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("ubfm"), int64_t{11}, int64_t{27}, int64_t{0}, int64_t{0}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("cbz"), int64_t{11}, ".Lr5a_jt_dcz"), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("ldr-h"), int64_t{0}, int64_t{31}, int64_t{512}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("sbfm"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{15}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jt_dcz"), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("ldr-x"), int64_t{7}, int64_t{31}, int64_t{1064}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("add-i"), int64_t{11}, int64_t{31}, int64_t{1072}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{11}, int64_t{11}, int64_t{7}, int64_t{3}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("ldr-x"), int64_t{2}, int64_t{11}, int64_t{0}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{11}, int64_t{0}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("sub-r"), int64_t{0}, int64_t{0}, int64_t{2}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{0}, int64_t{2047}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("cmp-i"), int64_t{6}, int64_t{4094}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("bcond"), "hi", ".Lr5a_je_err"), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("movz"), int64_t{1}, int64_t{0}, int64_t{0}), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("movz"), int64_t{2}, int64_t{0}, int64_t{0}), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("cbz"), int64_t{0}, ".Lr5a_jt_dem"), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("sbfm"), int64_t{6}, int64_t{0}, int64_t{63}, int64_t{63}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("eor-r"), int64_t{2}, int64_t{0}, int64_t{6}), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("sub-r"), int64_t{2}, int64_t{2}, int64_t{6}), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("clz"), int64_t{3}, int64_t{2}), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("movz"), int64_t{11}, int64_t{64}, int64_t{0}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("sub-r"), int64_t{1}, int64_t{11}, int64_t{3}), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("add-r"), int64_t{2}, int64_t{0}, int64_t{6}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("lslv"), int64_t{2}, int64_t{2}, int64_t{3}), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("lsrv"), int64_t{2}, int64_t{2}, int64_t{3}), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jt_dem"), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("movz"), int64_t{11}, int64_t{0}, int64_t{0}), _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("cbz"), int64_t{7}, ".Lr5a_jt_db0"), _x_th_32);
  [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("movz"), int64_t{11}, int64_t{256}, int64_t{0}), _x_th_33);
  [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jt_db0"), _x_th_34);
  [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("add-r"), int64_t{11}, int64_t{11}, int64_t{1}), _x_th_35);
  [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("ldr-rw"), int64_t{0}, int64_t{12}, int64_t{11}, int64_t{1}), _x_th_36);
  [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_37);
  [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("str-rw"), int64_t{0}, int64_t{12}, int64_t{11}, int64_t{1}), _x_th_38);
  [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("orr-r-lsl"), int64_t{2}, int64_t{2}, int64_t{1}, int64_t{12}), _x_th_39);
  [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("orr-r-lsl"), int64_t{2}, int64_t{2}, int64_t{11}, int64_t{16}), _x_th_40);
  [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("str-w"), int64_t{2}, int64_t{22}, int64_t{0}), _x_th_41);
  [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("add-i"), int64_t{22}, int64_t{22}, int64_t{4}), _x_th_42);
  [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("movz"), int64_t{10}, int64_t{512}, int64_t{0}), _x_th_43);
  [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("cbz"), int64_t{7}, ".Lr5a_jt_ab0"), _x_th_44);
  [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("movz"), int64_t{10}, int64_t{768}, int64_t{0}), _x_th_45);
  [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jt_ab0"), _x_th_46);
  [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("ubfm"), int64_t{27}, int64_t{27}, int64_t{1}, int64_t{63}), _x_th_47);
  [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("movz"), int64_t{13}, int64_t{0}, int64_t{0}), _x_th_48);
  [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("cbz"), int64_t{27}, ".Lr5a_jt_aend"), _x_th_49);
  [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jt_alp"), _x_th_50);
  [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("rbit"), int64_t{8}, int64_t{27}), _x_th_51);
  [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("clz"), int64_t{8}, int64_t{8}), _x_th_52);
  [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("sub-i"), int64_t{11}, int64_t{27}, int64_t{1}), _x_th_53);
  [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("and-r"), int64_t{27}, int64_t{27}, int64_t{11}), _x_th_54);
  [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("sub-r"), int64_t{9}, int64_t{8}, int64_t{13}), _x_th_55);
  [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("add-i"), int64_t{13}, int64_t{8}, int64_t{1}), _x_th_56);
  [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("add-i"), int64_t{11}, int64_t{31}, int64_t{514}), _x_th_57);
  [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{11}, int64_t{11}, int64_t{8}, int64_t{1}), _x_th_58);
  [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("ldr-h"), int64_t{14}, int64_t{11}, int64_t{0}), _x_th_59);
  [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("sbfm"), int64_t{14}, int64_t{14}, int64_t{0}, int64_t{15}), _x_th_60);
  [[maybe_unused]] const auto _x_th_62 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{14}, int64_t{1023}), _x_th_61);
  [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("cmp-i"), int64_t{6}, int64_t{2046}), _x_th_62);
  [[maybe_unused]] const auto _x_th_64 = al_cons(sexp(al_sym("bcond"), "hi", ".Lr5a_je_err"), _x_th_63);
  [[maybe_unused]] const auto _x_th_65 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jt_zrl"), _x_th_64);
  [[maybe_unused]] const auto _x_th_66 = al_cons(sexp(al_sym("cmp-i"), int64_t{9}, int64_t{16}), _x_th_65);
  [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_jt_asym"), _x_th_66);
  [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("sub-i"), int64_t{9}, int64_t{9}, int64_t{16}), _x_th_67);
  [[maybe_unused]] const auto _x_th_69 = al_cons(sexp(al_sym("add-i"), int64_t{11}, int64_t{10}, int64_t{240}), _x_th_68);
  [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("ldr-rw"), int64_t{0}, int64_t{12}, int64_t{11}, int64_t{1}), _x_th_69);
  [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_70);
  [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("str-rw"), int64_t{0}, int64_t{12}, int64_t{11}, int64_t{1}), _x_th_71);
  [[maybe_unused]] const auto _x_th_73 = al_cons(sexp(al_sym("orr-r-lsl"), int64_t{2}, int64_t{31}, int64_t{11}, int64_t{16}), _x_th_72);
  [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("str-w"), int64_t{2}, int64_t{22}, int64_t{0}), _x_th_73);
  [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("add-i"), int64_t{22}, int64_t{22}, int64_t{4}), _x_th_74);
  [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("b"), ".Lr5a_jt_zrl"), _x_th_75);
  [[maybe_unused]] const auto _x_th_77 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jt_asym"), _x_th_76);
  [[maybe_unused]] const auto _x_th_78 = al_cons(sexp(al_sym("sbfm"), int64_t{6}, int64_t{14}, int64_t{63}, int64_t{63}), _x_th_77);
  [[maybe_unused]] const auto _x_th_79 = al_cons(sexp(al_sym("eor-r"), int64_t{2}, int64_t{14}, int64_t{6}), _x_th_78);
  [[maybe_unused]] const auto _x_th_80 = al_cons(sexp(al_sym("sub-r"), int64_t{2}, int64_t{2}, int64_t{6}), _x_th_79);
  [[maybe_unused]] const auto _x_th_81 = al_cons(sexp(al_sym("clz"), int64_t{3}, int64_t{2}), _x_th_80);
  [[maybe_unused]] const auto _x_th_82 = al_cons(sexp(al_sym("movz"), int64_t{11}, int64_t{64}, int64_t{0}), _x_th_81);
  [[maybe_unused]] const auto _x_th_83 = al_cons(sexp(al_sym("sub-r"), int64_t{1}, int64_t{11}, int64_t{3}), _x_th_82);
  [[maybe_unused]] const auto _x_th_84 = al_cons(sexp(al_sym("add-r"), int64_t{2}, int64_t{14}, int64_t{6}), _x_th_83);
  [[maybe_unused]] const auto _x_th_85 = al_cons(sexp(al_sym("lslv"), int64_t{2}, int64_t{2}, int64_t{3}), _x_th_84);
  [[maybe_unused]] const auto _x_th_86 = al_cons(sexp(al_sym("lsrv"), int64_t{2}, int64_t{2}, int64_t{3}), _x_th_85);
  [[maybe_unused]] const auto _x_th_87 = al_cons(sexp(al_sym("orr-r-lsl"), int64_t{11}, int64_t{1}, int64_t{9}, int64_t{4}), _x_th_86);
  [[maybe_unused]] const auto _x_th_88 = al_cons(sexp(al_sym("add-r"), int64_t{11}, int64_t{11}, int64_t{10}), _x_th_87);
  [[maybe_unused]] const auto _x_th_89 = al_cons(sexp(al_sym("ldr-rw"), int64_t{0}, int64_t{12}, int64_t{11}, int64_t{1}), _x_th_88);
  [[maybe_unused]] const auto _x_th_90 = al_cons(sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_89);
  [[maybe_unused]] const auto _x_th_91 = al_cons(sexp(al_sym("str-rw"), int64_t{0}, int64_t{12}, int64_t{11}, int64_t{1}), _x_th_90);
  [[maybe_unused]] const auto _x_th_92 = al_cons(sexp(al_sym("orr-r-lsl"), int64_t{2}, int64_t{2}, int64_t{1}, int64_t{12}), _x_th_91);
  [[maybe_unused]] const auto _x_th_93 = al_cons(sexp(al_sym("orr-r-lsl"), int64_t{2}, int64_t{2}, int64_t{11}, int64_t{16}), _x_th_92);
  [[maybe_unused]] const auto _x_th_94 = al_cons(sexp(al_sym("str-w"), int64_t{2}, int64_t{22}, int64_t{0}), _x_th_93);
  [[maybe_unused]] const auto _x_th_95 = al_cons(sexp(al_sym("add-i"), int64_t{22}, int64_t{22}, int64_t{4}), _x_th_94);
  [[maybe_unused]] const auto _x_th_96 = al_cons(sexp(al_sym("cbnz"), int64_t{27}, ".Lr5a_jt_alp"), _x_th_95);
  [[maybe_unused]] const auto _x_th_97 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jt_aend"), _x_th_96);
  [[maybe_unused]] const auto _x_th_98 = al_cons(sexp(al_sym("cmp-i"), int64_t{13}, int64_t{63}), _x_th_97);
  [[maybe_unused]] const auto _x_th_99 = al_cons(sexp(al_sym("bcond"), "ge", ".Lr5a_je_bdn"), _x_th_98);
  [[maybe_unused]] const auto _x_th_100 = al_cons(sexp(al_sym("ldr-rw"), int64_t{0}, int64_t{12}, int64_t{10}, int64_t{1}), _x_th_99);
  [[maybe_unused]] const auto _x_th_101 = al_cons(sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_100);
  [[maybe_unused]] const auto _x_th_102 = al_cons(sexp(al_sym("str-rw"), int64_t{0}, int64_t{12}, int64_t{10}, int64_t{1}), _x_th_101);
  [[maybe_unused]] const auto _x_th_103 = al_cons(sexp(al_sym("orr-r-lsl"), int64_t{2}, int64_t{31}, int64_t{10}, int64_t{16}), _x_th_102);
  [[maybe_unused]] const auto _x_th_104 = al_cons(sexp(al_sym("str-w"), int64_t{2}, int64_t{22}, int64_t{0}), _x_th_103);
  return al_cons(sexp(al_sym("add-i"), int64_t{22}, int64_t{22}, int64_t{4}), _x_th_104);
}

/// Emit AArch64 NEON `flt 15 mode=0/1/4/5/11/12/13/15` fused JPEG fast & opt encoder (Gray8, Y420, RGB24->Y420, Y444).
// local
[[nodiscard]] AlVal xa_r5a_jenc_row_onto(auto acc) {
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jenc_row"), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{1216}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("str-x"), int64_t{19}, int64_t{31}, int64_t{1120}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("str-x"), int64_t{20}, int64_t{31}, int64_t{1128}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("str-x"), int64_t{21}, int64_t{31}, int64_t{1136}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("str-x"), int64_t{22}, int64_t{31}, int64_t{1144}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("str-x"), int64_t{23}, int64_t{31}, int64_t{1152}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("str-x"), int64_t{24}, int64_t{31}, int64_t{1160}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("str-x"), int64_t{25}, int64_t{31}, int64_t{1168}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("str-x"), int64_t{26}, int64_t{31}, int64_t{1176}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("str-x"), int64_t{27}, int64_t{31}, int64_t{1184}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("mov-rr"), int64_t{19}, int64_t{1}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("mov-rr"), int64_t{20}, int64_t{2}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("mov-rr"), int64_t{21}, int64_t{3}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("str-x"), int64_t{5}, int64_t{31}, int64_t{1024}), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{15}, int64_t{4}, int64_t{27}), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{1032}), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("str-x"), int64_t{4}, int64_t{31}, int64_t{1040}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("ldr-w"), int64_t{22}, int64_t{19}, int64_t{0}), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("add-r"), int64_t{22}, int64_t{19}, int64_t{22}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("ldr-w"), int64_t{23}, int64_t{19}, int64_t{4}), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("add-r"), int64_t{23}, int64_t{19}, int64_t{23}), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{4}), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_je_io"), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{5}), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_je_io"), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{15}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_je_nf"), _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("lbl"), ".Lr5a_je_io"), _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}), _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("sub-i"), int64_t{23}, int64_t{23}, int64_t{1600}), _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("b"), ".Lr5a_je_rs"), _x_th_33);
    [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("lbl"), ".Lr5a_je_nf"), _x_th_34);
    [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("sub-i"), int64_t{23}, int64_t{23}, int64_t{3072}), _x_th_35);
    [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("lbl"), ".Lr5a_je_rs"), _x_th_36);
    [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{1048}), _x_th_37);
    [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("ldur-x"), int64_t{24}, int64_t{19}, int64_t{12}), _x_th_38);
    [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("ldr-w"), int64_t{25}, int64_t{19}, int64_t{20}), _x_th_39);
    [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("ldr-w"), int64_t{0}, int64_t{19}, int64_t{28}), _x_th_40);
    [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("sub-i"), int64_t{0}, int64_t{0}, int64_t{2048}), _x_th_41);
    [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{1072}), _x_th_42);
    [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("ldr-w"), int64_t{0}, int64_t{19}, int64_t{32}), _x_th_43);
    [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("sub-i"), int64_t{0}, int64_t{0}, int64_t{2048}), _x_th_44);
    [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{1080}), _x_th_45);
    [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("ldr-w"), int64_t{0}, int64_t{19}, int64_t{36}), _x_th_46);
    [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("sub-i"), int64_t{0}, int64_t{0}, int64_t{2048}), _x_th_47);
    [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{1088}), _x_th_48);
    [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("movz"), int64_t{26}, int64_t{0}, int64_t{0}), _x_th_49);
    [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jem_lp"), _x_th_50);
    [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{1040}), _x_th_51);
    [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("cmp-r"), int64_t{26}, int64_t{0}), _x_th_52);
    [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr5a_je_dn"), _x_th_53);
    [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("cmp-r"), int64_t{22}, int64_t{23}), _x_th_54);
    [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("bcond"), "hi", ".Lr5a_je_dn"), _x_th_55);
    [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{1024}), _x_th_56);
    [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{13}), _x_th_57);
    [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_je_rgb8"), _x_th_58);
    [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{11}), _x_th_59);
    [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_je_r16g"), _x_th_60);
    [[maybe_unused]] const auto _x_th_62 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{15}), _x_th_61);
    [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_je_nrgb"), _x_th_62);
    return al_cons(sexp(al_sym("lbl"), ".Lr5a_je_r16g"), _x_th_63);
  }();
  const auto a1 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = xa_r5a_jenc_rgb8(xa_r5a_jenc_rgb16(a0));
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5a_je_nrgb"), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{1056}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeb_lp"), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ldr-x"), int64_t{5}, int64_t{31}, int64_t{1024}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("ldr-x"), int64_t{7}, int64_t{31}, int64_t{1056}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("cbz"), int64_t{5}, ".Lr5a_jeb_g"), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{4}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_jeb_y4"), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeb_g"), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{20}, int64_t{26}, int64_t{3}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("ldr-x"), int64_t{8}, int64_t{31}, int64_t{1032}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{1064}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("b"), ".Lr5a_jeb_ld"), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeb_y4"), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{12}), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jeb_s2"), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{13}), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jeb_r8"), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{11}), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jeb_r16"), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{15}), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jeb_r16"), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("ldr-x"), int64_t{8}, int64_t{31}, int64_t{1032}), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{4}), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr5a_jeb_s1c"), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{20}, int64_t{26}, int64_t{4}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{7}, int64_t{0}, int64_t{0}), _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{6}, int64_t{0}, int64_t{3}), _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{2}), _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_jeb_s1y"), _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{6}, int64_t{8}, int64_t{3}), _x_th_33);
    [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeb_s1y"), _x_th_34);
    [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_35);
    [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{1064}), _x_th_36);
    [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("b"), ".Lr5a_jeb_ld"), _x_th_37);
    [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeb_s1c"), _x_th_38);
    [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{20}, int64_t{26}, int64_t{3}), _x_th_39);
    [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{6}, int64_t{8}, int64_t{4}), _x_th_40);
    [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{4}), _x_th_41);
    [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jeb_s1cb"), _x_th_42);
    [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{6}, int64_t{8}, int64_t{2}), _x_th_43);
    [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeb_s1cb"), _x_th_44);
    [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("ubfm"), int64_t{8}, int64_t{8}, int64_t{1}, int64_t{63}), _x_th_45);
    [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("sub-i"), int64_t{0}, int64_t{7}, int64_t{3}), _x_th_46);
    [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{1064}), _x_th_47);
    [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("b"), ".Lr5a_jeb_ld"), _x_th_48);
    [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeb_s2"), _x_th_49);
    [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("ldr-x"), int64_t{8}, int64_t{31}, int64_t{1032}), _x_th_50);
    [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{20}, int64_t{26}, int64_t{3}), _x_th_51);
    [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("cbz"), int64_t{7}, ".Lr5a_jeb_s2g"), _x_th_52);
    [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{6}, int64_t{8}, int64_t{3}), _x_th_53);
    [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{1}), _x_th_54);
    [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jeb_s2g"), _x_th_55);
    [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{6}, int64_t{8}, int64_t{3}), _x_th_56);
    [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeb_s2g"), _x_th_57);
    [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("str-x"), int64_t{7}, int64_t{31}, int64_t{1064}), _x_th_58);
    [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("b"), ".Lr5a_jeb_ld"), _x_th_59);
    [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeb_r8"), _x_th_60);
    [[maybe_unused]] const auto _x_th_62 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{31}, int64_t{640}), _x_th_61);
    [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{6}, int64_t{7}, int64_t{6}), _x_th_62);
    [[maybe_unused]] const auto _x_th_64 = al_cons(sexp(al_sym("movz"), int64_t{8}, int64_t{8}, int64_t{0}), _x_th_63);
    [[maybe_unused]] const auto _x_th_65 = al_cons(sexp(al_sym("str-x"), int64_t{7}, int64_t{31}, int64_t{1064}), _x_th_64);
    [[maybe_unused]] const auto _x_th_66 = al_cons(sexp(al_sym("b"), ".Lr5a_jeb_ld"), _x_th_65);
    [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeb_r16"), _x_th_66);
    [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{4}), _x_th_67);
    [[maybe_unused]] const auto _x_th_69 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr5a_jeb_r16c"), _x_th_68);
    [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{31}, int64_t{640}), _x_th_69);
    [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{7}, int64_t{0}, int64_t{0}), _x_th_70);
    [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{6}, int64_t{0}, int64_t{3}), _x_th_71);
    [[maybe_unused]] const auto _x_th_73 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{2}), _x_th_72);
    [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_jeb_r16y"), _x_th_73);
    [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{6}, int64_t{128}), _x_th_74);
    [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeb_r16y"), _x_th_75);
    [[maybe_unused]] const auto _x_th_77 = al_cons(sexp(al_sym("movz"), int64_t{8}, int64_t{16}, int64_t{0}), _x_th_76);
    [[maybe_unused]] const auto _x_th_78 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_77);
    [[maybe_unused]] const auto _x_th_79 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{1064}), _x_th_78);
    [[maybe_unused]] const auto _x_th_80 = al_cons(sexp(al_sym("b"), ".Lr5a_jeb_ld"), _x_th_79);
    [[maybe_unused]] const auto _x_th_81 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeb_r16c"), _x_th_80);
    [[maybe_unused]] const auto _x_th_82 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{31}, int64_t{896}), _x_th_81);
    [[maybe_unused]] const auto _x_th_83 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{4}), _x_th_82);
    [[maybe_unused]] const auto _x_th_84 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jeb_r16cb"), _x_th_83);
    [[maybe_unused]] const auto _x_th_85 = al_cons(sexp(al_sym("add-i"), int64_t{6}, int64_t{6}, int64_t{64}), _x_th_84);
    [[maybe_unused]] const auto _x_th_86 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeb_r16cb"), _x_th_85);
    [[maybe_unused]] const auto _x_th_87 = al_cons(sexp(al_sym("movz"), int64_t{8}, int64_t{8}, int64_t{0}), _x_th_86);
    [[maybe_unused]] const auto _x_th_88 = al_cons(sexp(al_sym("sub-i"), int64_t{0}, int64_t{7}, int64_t{3}), _x_th_87);
    [[maybe_unused]] const auto _x_th_89 = al_cons(sexp(al_sym("str-x"), int64_t{0}, int64_t{31}, int64_t{1064}), _x_th_88);
    [[maybe_unused]] const auto _x_th_90 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jeb_ld"), _x_th_89);
    return xa_r5a_jenc_ld8x8_neon(_x_th_90);
  }();
  const auto a2 = xa_r5a_fdct_pass_onto(a1, ".Lr5a_jfp1", int64_t{256}, int64_t{0}, nullptr);
  const auto a3 = xa_r5a_trn_quad(
    xa_r5a_trn_quad(
      xa_r5a_trn_quad(
        xa_r5a_trn_quad(a2, int64_t{0}, int64_t{256}),
        int64_t{16},
        int64_t{384}
      ),
      int64_t{128},
      int64_t{272}
    ),
    int64_t{144},
    int64_t{400}
  );
  const auto a4 = xa_r5a_fdct_pass_onto(a3, ".Lr5a_jfp2", int64_t{256}, int64_t{0}, true);
  [[maybe_unused]] const auto _x_th_1 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = xa_r5a_jenc_quant_neon(a4);
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{31}, int64_t{1048}), _x_th_1);
    return al_cons(sexp(al_sym("cbnz"), int64_t{0}, ".Lr5a_je_tok"), _x_th_2);
  }();
  [[maybe_unused]] const auto _x_th_2 = xa_r5a_jenc_huff(_x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("b"), ".Lr5a_je_bdn"), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = xa_r5a_jenc_tok(_x_th_3);
  return xa_r5a_jenc_row_epilogue(_x_th_4);
}

/// Emit AArch64 NEON 16-pixel NV12/NV21 chroma load (`ld2 {v4.8b,v5.8b}, [x3], #16`) + 2x replicate -> v4..v7 (u16), Y -> v0..v1.
// local
[[nodiscard]] AlVal xa_r5a_nv12_ld(auto pfx, auto acc) {
  const auto lsw = al_cat(pfx, "_sw");
  const auto ldn = al_cat(pfx, "_dn");
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("raw-u32"), int64_t{215973988}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(al_list(al_sym("tbnz"), int64_t{7}, int64_t{1}, lsw), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("raw-u32"), int64_t{1308899460}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("raw-u32"), int64_t{1308965030}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(al_list(al_sym("b"), ldn), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(al_list(al_sym("lbl"), lsw), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("raw-u32"), int64_t{1308899462}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("raw-u32"), int64_t{1308965028}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(al_list(al_sym("lbl"), ldn), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(xa_r4a_r2(int64_t{1862837248}, int64_t{5}, int64_t{4}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{4}, int64_t{4}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(xa_r4a_r2(int64_t{1862837248}, int64_t{7}, int64_t{6}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{6}, int64_t{6}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{0}, int64_t{2}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(xa_r4a_r2(int64_t{1862837248}, int64_t{1}, int64_t{0}), _x_th_15);
  return al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{0}, int64_t{0}), _x_th_16);
}

/// Emit AArch64 NEON `flt 10 bpp=13` 16-pixel semi-planar NV12/NV21 -> RGBA32 (`ld2` + `st4.16b`, 64B/iter).
/// Entry: x1=dp, x2=yp, x3=uvp, x4=w, x15=subm (0=NV12 studio, 1=NV12 full, 2=NV21 studio, 3=NV21 full).
// local
[[nodiscard]] AlVal xa_r5a_nv12_onto(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5a_nv12"), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{4}, int64_t{4}, int64_t{63}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{6}, int64_t{60}, int64_t{59}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("cbz"), int64_t{6}, ".Lr5a_col_z"), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{15}, int64_t{0}, int64_t{3}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("mov-rr"), int64_t{12}, int64_t{6}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("raw-u32"), int64_t{1325918195}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("tbnz"), int64_t{7}, int64_t{0}, ".Lr5a_nvf"), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = xa_r5a_dup_s4_full(int64_t{20}, int64_t{19077}, _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = xa_r5a_dup_s4_full(int64_t{21}, int64_t{26149}, _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = xa_r5a_dup_s4_full(int64_t{22}, int64_t{6419}, _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = xa_r5a_dup_s4_full(int64_t{23}, int64_t{13320}, _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = xa_r5a_dup_s4_full(int64_t{24}, int64_t{33050}, _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = xa_r5a_dup_s4_full(int64_t{25}, int64_t{-14234}, _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = xa_r5a_dup_s4_full(int64_t{26}, int64_t{8708}, _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("lbl"), ".Lr5a_nvs_lp"), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = xa_r5a_nv12_ld(".Lr5a_nvs", _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = xa_r5a_dup_s4_full(int64_t{18}, int64_t{-17685}, _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = xa_r5a_vp8_yuv8(int64_t{0}, int64_t{4}, int64_t{6}, _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("v-mov"), int64_t{0}, int64_t{28}), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("v-mov"), int64_t{4}, int64_t{29}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("v-mov"), int64_t{6}, int64_t{30}), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = xa_r5a_vp8_yuv8(int64_t{1}, int64_t{5}, int64_t{7}, _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{16}, int64_t{0}), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{17}, int64_t{4}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{18}, int64_t{6}), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(xa_r4a_r2(int64_t{1847666688}, int64_t{16}, int64_t{28}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(xa_r4a_r2(int64_t{1847666688}, int64_t{17}, int64_t{29}), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = al_cons(xa_r4a_r2(int64_t{1847666688}, int64_t{18}, int64_t{30}), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("raw-u32"), int64_t{1285488688}), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("sub-i"), int64_t{12}, int64_t{12}, int64_t{16}), _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("cbnz"), int64_t{12}, ".Lr5a_nvs_lp"), _x_th_32);
  [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{6}), _x_th_33);
  [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("b"), ".Lr5a_col_r"), _x_th_34);
  [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("lbl"), ".Lr5a_nvf"), _x_th_35);
  [[maybe_unused]] const auto _x_th_37 = xa_r5a_dup_s4_full(int64_t{20}, int64_t{91881}, _x_th_36);
  [[maybe_unused]] const auto _x_th_38 = xa_r5a_dup_s4_full(int64_t{21}, int64_t{-22554}, _x_th_37);
  [[maybe_unused]] const auto _x_th_39 = xa_r5a_dup_s4_full(int64_t{22}, int64_t{-46802}, _x_th_38);
  [[maybe_unused]] const auto _x_th_40 = xa_r5a_dup_s4_full(int64_t{23}, int64_t{116130}, _x_th_39);
  [[maybe_unused]] const auto _x_th_41 = xa_r5a_dup_s4_full(int64_t{24}, int64_t{32768}, _x_th_40);
  [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("movz"), int64_t{14}, int64_t{128}, int64_t{0}), _x_th_41);
  [[maybe_unused]] const auto _x_th_43 = al_cons(xa_r4a_r2(int64_t{1308756992}, int64_t{26}, int64_t{14}), _x_th_42);
  [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("lbl"), ".Lr5a_nvf_lp"), _x_th_43);
  [[maybe_unused]] const auto _x_th_45 = xa_r5a_nv12_ld(".Lr5a_nvf", _x_th_44);
  [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{4}, int64_t{4}, int64_t{26}), _x_th_45);
  [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{5}, int64_t{5}, int64_t{26}), _x_th_46);
  [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{6}, int64_t{6}, int64_t{26}), _x_th_47);
  [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("v-sub"), al_sym("h8"), int64_t{7}, int64_t{7}, int64_t{26}), _x_th_48);
  [[maybe_unused]] const auto _x_th_50 = xa_r5a_jpeg_ycc8(int64_t{0}, int64_t{4}, int64_t{6}, _x_th_49);
  [[maybe_unused]] const auto _x_th_51 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{16}, int64_t{28}), _x_th_50);
  [[maybe_unused]] const auto _x_th_52 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{17}, int64_t{29}), _x_th_51);
  [[maybe_unused]] const auto _x_th_53 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{18}, int64_t{30}), _x_th_52);
  [[maybe_unused]] const auto _x_th_54 = xa_r5a_jpeg_ycc8(int64_t{1}, int64_t{5}, int64_t{7}, _x_th_53);
  [[maybe_unused]] const auto _x_th_55 = al_cons(xa_r4a_r2(int64_t{1847666688}, int64_t{16}, int64_t{28}), _x_th_54);
  [[maybe_unused]] const auto _x_th_56 = al_cons(xa_r4a_r2(int64_t{1847666688}, int64_t{17}, int64_t{29}), _x_th_55);
  [[maybe_unused]] const auto _x_th_57 = al_cons(xa_r4a_r2(int64_t{1847666688}, int64_t{18}, int64_t{30}), _x_th_56);
  [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("raw-u32"), int64_t{1285488688}), _x_th_57);
  [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("sub-i"), int64_t{12}, int64_t{12}, int64_t{16}), _x_th_58);
  [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("cbnz"), int64_t{12}, ".Lr5a_nvf_lp"), _x_th_59);
  [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{6}), _x_th_60);
  return al_cons(sexp(al_sym("b"), ".Lr5a_col_r"), _x_th_61);
}

/// Top-level AArch64 NEON color leaf (`rt_r5_color_hw`: flt 9/10/11 row & strip color kernels).
// local
[[nodiscard]] AlVal xa_r5a_color_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("ubfm"), int64_t{15}, int64_t{0}, int64_t{12}, int64_t{63}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("ubfm"), int64_t{5}, int64_t{0}, int64_t{4}, int64_t{7}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{3}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = xa_r5a_color_row_onto(_x_th_4);
    [[maybe_unused]] const auto _x_th_6 = xa_r5a_color_rgb420_onto(_x_th_5);
    [[maybe_unused]] const auto _x_th_7 = xa_r5a_color_onto(_x_th_6);
    [[maybe_unused]] const auto _x_th_8 = xa_r5a_nv12_onto(_x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("lbl"), ".Lr5a_col_z"), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("lbl"), ".Lr5a_col_r"), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}), _x_th_11);
    return al_cons(sexp(al_sym("ret")), _x_th_12);
  }());
}

/// Emit AArch64 NEON `flt 19 mode=2` (bpp=8 on rt_r5_jdec_hw) 8x8 Progressive Strip IDCT reusing Wave M1A NEON IDCT!
// local
[[nodiscard]] AlVal xa_r5a_jprog_idct_onto(auto acc) {
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = acc;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jprog_idct"), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{640}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("str-x"), int64_t{19}, int64_t{31}, int64_t{512}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("str-x"), int64_t{20}, int64_t{31}, int64_t{520}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("str-x"), int64_t{21}, int64_t{31}, int64_t{528}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("str-x"), int64_t{22}, int64_t{31}, int64_t{536}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("str-x"), int64_t{23}, int64_t{31}, int64_t{544}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("str-x"), int64_t{24}, int64_t{31}, int64_t{552}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("str-x"), int64_t{25}, int64_t{31}, int64_t{560}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("str-x"), int64_t{26}, int64_t{31}, int64_t{568}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("str-x"), int64_t{27}, int64_t{31}, int64_t{576}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("mov-rr"), int64_t{19}, int64_t{1}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("mov-rr"), int64_t{20}, int64_t{2}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("mov-rr"), int64_t{21}, int64_t{3}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("mov-rr"), int64_t{22}, int64_t{15}), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("mov-rr"), int64_t{23}, int64_t{4}), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("ubfm"), int64_t{24}, int64_t{15}, int64_t{61}, int64_t{60}), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("movz"), int64_t{25}, int64_t{0}, int64_t{0}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jpi_by"), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("cmp-r"), int64_t{25}, int64_t{23}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr5a_jpi_dn"), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("movz"), int64_t{26}, int64_t{0}, int64_t{0}), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jpi_bx"), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("cmp-r"), int64_t{26}, int64_t{22}), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr5a_jpi_byn"), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("mul"), int64_t{6}, int64_t{25}, int64_t{22}), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{6}, int64_t{26}), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{6}, int64_t{20}, int64_t{6}, int64_t{7}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{25}, int64_t{61}, int64_t{60}), _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("mul"), int64_t{27}, int64_t{0}, int64_t{24}), _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{27}, int64_t{27}, int64_t{26}, int64_t{3}), _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("add-r"), int64_t{27}, int64_t{27}, int64_t{19}), _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("ldr-x"), int64_t{0}, int64_t{6}, int64_t{0}), _x_th_33);
    [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{16}, int64_t{63}), _x_th_34);
    [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("movz"), int64_t{7}, int64_t{8}, int64_t{0}), _x_th_35);
    [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jpi_dck"), _x_th_36);
    [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("add-r"), int64_t{1}, int64_t{6}, int64_t{7}), _x_th_37);
    [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("ldr-x"), int64_t{1}, int64_t{1}, int64_t{0}), _x_th_38);
    [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("orr-r"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_39);
    [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("add-i"), int64_t{7}, int64_t{7}, int64_t{8}), _x_th_40);
    [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{128}), _x_th_41);
    [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_jpi_dck"), _x_th_42);
    [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("cbnz"), int64_t{0}, ".Lr5a_jpi_fl"), _x_th_43);
    [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("ldr-h"), int64_t{0}, int64_t{6}, int64_t{0}), _x_th_44);
    [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("sbfm"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{15}), _x_th_45);
    [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("ldr-h"), int64_t{1}, int64_t{21}, int64_t{0}), _x_th_46);
    [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("sbfm"), int64_t{1}, int64_t{1}, int64_t{0}, int64_t{15}), _x_th_47);
    [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("mul"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_48);
    [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{4}), _x_th_49);
    [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("sbfm"), int64_t{0}, int64_t{0}, int64_t{3}, int64_t{63}), _x_th_50);
    [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("add-i"), int64_t{0}, int64_t{0}, int64_t{128}), _x_th_51);
    [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}), _x_th_52);
    [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("bcond"), "ge", ".Lr5a_jpi_dc1"), _x_th_53);
    [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_54);
    [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jpi_dc1"), _x_th_55);
    [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{255}), _x_th_56);
    [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("bcond"), "le", ".Lr5a_jpi_dc2"), _x_th_57);
    [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{255}, int64_t{0}), _x_th_58);
    [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jpi_dc2"), _x_th_59);
    [[maybe_unused]] const auto _x_th_61 = al_cons(xa_r4a_r2(int64_t{1308691456}, int64_t{0}, int64_t{0}), _x_th_60);
    [[maybe_unused]] const auto _x_th_62 = al_cons(sexp(al_sym("mov-rr"), int64_t{1}, int64_t{27}), _x_th_61);
    [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("movz"), int64_t{2}, int64_t{8}, int64_t{0}), _x_th_62);
    [[maybe_unused]] const auto _x_th_64 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jpi_dcl"), _x_th_63);
    [[maybe_unused]] const auto _x_th_65 = al_cons(sexp(al_sym("str-d"), int64_t{0}, int64_t{1}, int64_t{0}), _x_th_64);
    [[maybe_unused]] const auto _x_th_66 = al_cons(sexp(al_sym("add-r"), int64_t{1}, int64_t{1}, int64_t{24}), _x_th_65);
    [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("sub-i"), int64_t{2}, int64_t{2}, int64_t{1}), _x_th_66);
    [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("cbnz"), int64_t{2}, ".Lr5a_jpi_dcl"), _x_th_67);
    [[maybe_unused]] const auto _x_th_69 = al_cons(sexp(al_sym("b"), ".Lr5a_jpi_bxn"), _x_th_68);
    [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jpi_fl"), _x_th_69);
    [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("movz"), int64_t{7}, int64_t{0}, int64_t{0}), _x_th_70);
    [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("add-i"), int64_t{8}, int64_t{21}, int64_t{128}), _x_th_71);
    [[maybe_unused]] const auto _x_th_73 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jpi_sc"), _x_th_72);
    [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{9}, int64_t{6}, int64_t{7}, int64_t{1}), _x_th_73);
    [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("ldr-h"), int64_t{0}, int64_t{9}, int64_t{0}), _x_th_74);
    [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("sbfm"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{15}), _x_th_75);
    [[maybe_unused]] const auto _x_th_77 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{10}, int64_t{21}, int64_t{7}, int64_t{1}), _x_th_76);
    [[maybe_unused]] const auto _x_th_78 = al_cons(sexp(al_sym("ldr-h"), int64_t{1}, int64_t{10}, int64_t{0}), _x_th_77);
    [[maybe_unused]] const auto _x_th_79 = al_cons(sexp(al_sym("sbfm"), int64_t{1}, int64_t{1}, int64_t{0}, int64_t{15}), _x_th_78);
    [[maybe_unused]] const auto _x_th_80 = al_cons(sexp(al_sym("mul"), int64_t{0}, int64_t{0}, int64_t{1}), _x_th_79);
    [[maybe_unused]] const auto _x_th_81 = al_cons(sexp(al_sym("add-r"), int64_t{11}, int64_t{8}, int64_t{7}), _x_th_80);
    [[maybe_unused]] const auto _x_th_82 = al_cons(sexp(al_sym("ldr-b"), int64_t{2}, int64_t{11}, int64_t{0}), _x_th_81);
    [[maybe_unused]] const auto _x_th_83 = al_cons(sexp(al_sym("add-i"), int64_t{12}, int64_t{31}, int64_t{0}), _x_th_82);
    [[maybe_unused]] const auto _x_th_84 = al_cons(sexp(al_sym("add-r-lsl"), int64_t{12}, int64_t{12}, int64_t{2}, int64_t{2}), _x_th_83);
    [[maybe_unused]] const auto _x_th_85 = al_cons(sexp(al_sym("str-w"), int64_t{0}, int64_t{12}, int64_t{0}), _x_th_84);
    [[maybe_unused]] const auto _x_th_86 = al_cons(sexp(al_sym("add-i"), int64_t{7}, int64_t{7}, int64_t{1}), _x_th_85);
    [[maybe_unused]] const auto _x_th_87 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{64}), _x_th_86);
    return al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_jpi_sc"), _x_th_87);
  }();
  const auto a1 = xa_r5a_idct_pass_onto(
    a0,
    ".Lr5a_jpip1",
    int64_t{0},
    int64_t{0},
    int64_t{1024},
    int64_t{11}
  );
  const auto a2 = xa_r5a_trn_quad(
    xa_r5a_trn_quad(
      xa_r5a_trn_quad(
        xa_r5a_trn_quad(a1, int64_t{0}, int64_t{256}),
        int64_t{16},
        int64_t{384}
      ),
      int64_t{128},
      int64_t{272}
    ),
    int64_t{144},
    int64_t{400}
  );
  const auto a3 = xa_r5a_idct_pass_onto(
    a2,
    ".Lr5a_jpip2",
    int64_t{256},
    int64_t{0},
    int64_t{131072},
    int64_t{18}
  );
  [[maybe_unused]] const auto _x_th_1 = xa_r5a_idct_st8_half(
    xa_r5a_idct_st8_half(
      [&]() -> AlVal {
        [[maybe_unused]] const auto _x_th_1 = a3;
        [[maybe_unused]] const auto _x_th_2 = xa_r5a_dup_s4(int64_t{27}, int64_t{128}, _x_th_1);
        [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("mov-rr"), int64_t{0}, int64_t{27}), _x_th_2);
        return al_cons(sexp(al_sym("mov-rr"), int64_t{1}, int64_t{24}), _x_th_3);
      }(),
      int64_t{0}
    ),
    int64_t{16}
  );
  [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jpi_bxn"), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("add-i"), int64_t{26}, int64_t{26}, int64_t{1}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("b"), ".Lr5a_jpi_bx"), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jpi_byn"), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("add-i"), int64_t{25}, int64_t{25}, int64_t{1}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("b"), ".Lr5a_jpi_by"), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jpi_dn"), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("ldr-x"), int64_t{19}, int64_t{31}, int64_t{512}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("ldr-x"), int64_t{20}, int64_t{31}, int64_t{520}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("ldr-x"), int64_t{21}, int64_t{31}, int64_t{528}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("ldr-x"), int64_t{22}, int64_t{31}, int64_t{536}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("ldr-x"), int64_t{23}, int64_t{31}, int64_t{544}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("ldr-x"), int64_t{24}, int64_t{31}, int64_t{552}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("ldr-x"), int64_t{25}, int64_t{31}, int64_t{560}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("ldr-x"), int64_t{26}, int64_t{31}, int64_t{568}), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("ldr-x"), int64_t{27}, int64_t{31}, int64_t{576}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{640}), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}), _x_th_18);
  return al_cons(sexp(al_sym("b"), ".Lr5a_jd_r"), _x_th_19);
}

/// Top-level AArch64 NEON fused JPEG decoder leaf (`rt_r5_jdec_hw`: flt 16 modes 0..9 & flt 19 bpp=8 8x8 prog IDCT).
// local
[[nodiscard]] AlVal xa_r5a_jdec_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("ubfm"), int64_t{15}, int64_t{0}, int64_t{12}, int64_t{63}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("ubfm"), int64_t{5}, int64_t{0}, int64_t{4}, int64_t{7}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{3}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{8}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jprog_idct"), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{2}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_jd_z"), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = xa_r5a_jdec_row_onto(_x_th_8);
    [[maybe_unused]] const auto _x_th_10 = xa_r5a_jprog_idct_onto(_x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jd_z"), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jd_r"), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}), _x_th_13);
    return al_cons(sexp(al_sym("ret")), _x_th_14);
  }());
}

/// Emit AArch64 pure-GPR SWAR `flt 14` JPEG token bitstream emitter (x1=dp, x2=toks, x3=htab, x4=cnt).
// local
[[nodiscard]] AlVal xa_r5a_jenc_emit_onto(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr5a_jtok_emit"), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("cbnz"), int64_t{5}, ".Lr5a_je_z"), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("ldr-w"), int64_t{5}, int64_t{1}, int64_t{0}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("add-r"), int64_t{5}, int64_t{1}, int64_t{5}), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ldr-w"), int64_t{8}, int64_t{1}, int64_t{4}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("sub-i"), int64_t{8}, int64_t{8}, int64_t{16}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("add-r"), int64_t{8}, int64_t{1}, int64_t{8}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("ldur-x"), int64_t{12}, int64_t{1}, int64_t{12}), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("ldr-w"), int64_t{13}, int64_t{1}, int64_t{20}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("movz"), int64_t{9}, int64_t{0}, int64_t{0}), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("movz"), int64_t{14}, int64_t{257}, int64_t{0}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("movk"), int64_t{14}, int64_t{257}, int64_t{1}), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("movz"), int64_t{15}, int64_t{32896}, int64_t{0}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("movk"), int64_t{15}, int64_t{32896}, int64_t{1}), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("lbl"), ".Lr5a_je14_lp"), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("cmp-r"), int64_t{9}, int64_t{4}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr5a_je14_dr"), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("cmp-r"), int64_t{5}, int64_t{8}), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("bcond"), "hi", ".Lr5a_je14_dr"), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("ldr-rw"), int64_t{7}, int64_t{2}, int64_t{9}, int64_t{1}), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{7}, int64_t{26}, int64_t{31}), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("cbnz"), int64_t{6}, ".Lr5a_je14_dr"), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("ubfm"), int64_t{11}, int64_t{7}, int64_t{16}, int64_t{25}), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("ldr-rw"), int64_t{0}, int64_t{3}, int64_t{11}, int64_t{1}), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{0}, int64_t{16}, int64_t{31}), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{15}), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("ubfm"), int64_t{11}, int64_t{7}, int64_t{12}, int64_t{15}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("add-r"), int64_t{10}, int64_t{6}, int64_t{11}), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("cmp-i"), int64_t{10}, int64_t{32}), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("bcond"), "hi", ".Lr5a_je14_dr"), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("lslv"), int64_t{0}, int64_t{0}, int64_t{11}), _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{7}, int64_t{0}, int64_t{11}), _x_th_32);
  [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("orr-r"), int64_t{0}, int64_t{0}, int64_t{7}), _x_th_33);
  [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("lslv"), int64_t{12}, int64_t{12}, int64_t{10}), _x_th_34);
  [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("orr-r"), int64_t{12}, int64_t{12}, int64_t{0}), _x_th_35);
  [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("add-r"), int64_t{13}, int64_t{13}, int64_t{10}), _x_th_36);
  [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("cmp-i"), int64_t{13}, int64_t{32}), _x_th_37);
  [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_je14_nx"), _x_th_38);
  [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("sub-i"), int64_t{13}, int64_t{13}, int64_t{32}), _x_th_39);
  [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("lsrv"), int64_t{0}, int64_t{12}, int64_t{13}), _x_th_40);
  [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{31}), _x_th_41);
  [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("mvn-r"), int64_t{6}, int64_t{0}), _x_th_42);
  [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("sub-r"), int64_t{6}, int64_t{6}, int64_t{14}), _x_th_43);
  [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("and-r"), int64_t{6}, int64_t{6}, int64_t{0}), _x_th_44);
  [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("and-r"), int64_t{6}, int64_t{6}, int64_t{15}), _x_th_45);
  [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("cbnz"), int64_t{6}, ".Lr5a_je14_ff"), _x_th_46);
  [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("rev32"), int64_t{0}, int64_t{0}), _x_th_47);
  [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("str-w"), int64_t{0}, int64_t{5}, int64_t{0}), _x_th_48);
  [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("add-i"), int64_t{5}, int64_t{5}, int64_t{4}), _x_th_49);
  [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("b"), ".Lr5a_je14_nx"), _x_th_50);
  [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("lbl"), ".Lr5a_je14_ff"), _x_th_51);
  [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("rev32"), int64_t{0}, int64_t{0}), _x_th_52);
  [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{4}, int64_t{0}), _x_th_53);
  [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("lbl"), ".Lr5a_je14_fl"), _x_th_54);
  [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("ubfm"), int64_t{7}, int64_t{0}, int64_t{0}, int64_t{7}), _x_th_55);
  [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("str-b"), int64_t{7}, int64_t{5}, int64_t{0}), _x_th_56);
  [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("add-i"), int64_t{5}, int64_t{5}, int64_t{1}), _x_th_57);
  [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("cmp-i"), int64_t{7}, int64_t{255}), _x_th_58);
  [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_je14_fn"), _x_th_59);
  [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("str-b"), int64_t{31}, int64_t{5}, int64_t{0}), _x_th_60);
  [[maybe_unused]] const auto _x_th_62 = al_cons(sexp(al_sym("add-i"), int64_t{5}, int64_t{5}, int64_t{1}), _x_th_61);
  [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("lbl"), ".Lr5a_je14_fn"), _x_th_62);
  [[maybe_unused]] const auto _x_th_64 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{8}, int64_t{63}), _x_th_63);
  [[maybe_unused]] const auto _x_th_65 = al_cons(sexp(al_sym("sub-i"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_64);
  [[maybe_unused]] const auto _x_th_66 = al_cons(sexp(al_sym("cbnz"), int64_t{6}, ".Lr5a_je14_fl"), _x_th_65);
  [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("lbl"), ".Lr5a_je14_nx"), _x_th_66);
  [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("add-i"), int64_t{9}, int64_t{9}, int64_t{1}), _x_th_67);
  [[maybe_unused]] const auto _x_th_69 = al_cons(sexp(al_sym("b"), ".Lr5a_je14_lp"), _x_th_68);
  [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("lbl"), ".Lr5a_je14_dr"), _x_th_69);
  [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("cmp-i"), int64_t{13}, int64_t{8}), _x_th_70);
  [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr5a_je14_ms"), _x_th_71);
  [[maybe_unused]] const auto _x_th_73 = al_cons(sexp(al_sym("sub-i"), int64_t{13}, int64_t{13}, int64_t{8}), _x_th_72);
  [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("lsrv"), int64_t{6}, int64_t{12}, int64_t{13}), _x_th_73);
  [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{6}, int64_t{0}, int64_t{7}), _x_th_74);
  [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("str-b"), int64_t{6}, int64_t{5}, int64_t{0}), _x_th_75);
  [[maybe_unused]] const auto _x_th_77 = al_cons(sexp(al_sym("add-i"), int64_t{5}, int64_t{5}, int64_t{1}), _x_th_76);
  [[maybe_unused]] const auto _x_th_78 = al_cons(sexp(al_sym("cmp-i"), int64_t{6}, int64_t{255}), _x_th_77);
  [[maybe_unused]] const auto _x_th_79 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_je14_dr"), _x_th_78);
  [[maybe_unused]] const auto _x_th_80 = al_cons(sexp(al_sym("str-b"), int64_t{31}, int64_t{5}, int64_t{0}), _x_th_79);
  [[maybe_unused]] const auto _x_th_81 = al_cons(sexp(al_sym("add-i"), int64_t{5}, int64_t{5}, int64_t{1}), _x_th_80);
  [[maybe_unused]] const auto _x_th_82 = al_cons(sexp(al_sym("b"), ".Lr5a_je14_dr"), _x_th_81);
  [[maybe_unused]] const auto _x_th_83 = al_cons(sexp(al_sym("lbl"), ".Lr5a_je14_ms"), _x_th_82);
  [[maybe_unused]] const auto _x_th_84 = al_cons(sexp(al_sym("movz"), int64_t{6}, int64_t{1}, int64_t{0}), _x_th_83);
  [[maybe_unused]] const auto _x_th_85 = al_cons(sexp(al_sym("lslv"), int64_t{6}, int64_t{6}, int64_t{13}), _x_th_84);
  [[maybe_unused]] const auto _x_th_86 = al_cons(sexp(al_sym("sub-i"), int64_t{6}, int64_t{6}, int64_t{1}), _x_th_85);
  [[maybe_unused]] const auto _x_th_87 = al_cons(sexp(al_sym("and-r"), int64_t{12}, int64_t{12}, int64_t{6}), _x_th_86);
  [[maybe_unused]] const auto _x_th_88 = al_cons(sexp(al_sym("sub-r"), int64_t{5}, int64_t{5}, int64_t{1}), _x_th_87);
  [[maybe_unused]] const auto _x_th_89 = al_cons(sexp(al_sym("str-w"), int64_t{5}, int64_t{1}, int64_t{0}), _x_th_88);
  [[maybe_unused]] const auto _x_th_90 = al_cons(sexp(al_sym("stur-x"), int64_t{12}, int64_t{1}, int64_t{12}), _x_th_89);
  [[maybe_unused]] const auto _x_th_91 = al_cons(sexp(al_sym("str-w"), int64_t{13}, int64_t{1}, int64_t{20}), _x_th_90);
  [[maybe_unused]] const auto _x_th_92 = al_cons(sexp(al_sym("str-w"), int64_t{9}, int64_t{1}, int64_t{56}), _x_th_91);
  [[maybe_unused]] const auto _x_th_93 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{1}, int64_t{0}), _x_th_92);
  return al_cons(sexp(al_sym("b"), ".Lr5a_je_r"), _x_th_93);
}

/// Top-level AArch64 NEON fused JPEG encoder leaf (`rt_r5_jenc_hw`: flt 14 SWAR emit & flt 15 modes 0/1/4/5/11/12/13/15).
// local
[[nodiscard]] AlVal xa_r5a_jenc_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("ubfm"), int64_t{15}, int64_t{0}, int64_t{12}, int64_t{63}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("ubfm"), int64_t{5}, int64_t{0}, int64_t{4}, int64_t{7}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("ubfm"), int64_t{0}, int64_t{0}, int64_t{0}, int64_t{3}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{14}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jtok_emit"), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{15}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_je_z"), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{0}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jenc_row"), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{1}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jenc_row"), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{4}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jenc_row"), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{5}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jenc_row"), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{11}), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jenc_row"), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{12}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jenc_row"), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{13}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr5a_jenc_row"), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{15}), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("bcond"), "ne", ".Lr5a_je_z"), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = xa_r5a_jenc_row_onto(_x_th_24);
    [[maybe_unused]] const auto _x_th_26 = xa_r5a_jenc_emit_onto(_x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("lbl"), ".Lr5a_je_z"), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("lbl"), ".Lr5a_je_r"), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}), _x_th_29);
    return al_cons(sexp(al_sym("ret")), _x_th_30);
  }());
}

/// Dispatch R5 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R5 leaf).
[[nodiscard]] AlVal xa_a64_r5_media_leaf_ir(auto fname, auto lbl) {
  if (al_equal(fname, "rt_r5_png_unfilter_hw")) {
    return xa_r5a_png_unfilter_ir(lbl);
  } else if (al_equal(fname, "rt_r5_media_ext_hw")) {
    return xa_r5a_media_ext_ir(lbl);
  } else if (al_equal(fname, "rt_r5_inflate_hw")) {
    return xa_r5a_inflate_ir(lbl);
  } else if (al_equal(fname, "rt_r5_color_hw")) {
    return xa_r5a_color_ir(lbl);
  } else if (al_equal(fname, "rt_r5_jdec_hw")) {
    return xa_r5a_jdec_ir(lbl);
  } else if (al_equal(fname, "rt_r5_jenc_hw")) {
    return xa_r5a_jenc_ir(lbl);
  } else if (al_equal(fname, "rt_r5_vp8l_xform_hw")) {
    return xa_r5a_vp8l_xform_ir(lbl);
  } else if (al_equal(fname, "rt_r5_idct8x8_hw")) {
    return xa_r5a_idct8x8_ir(lbl);
  } else if (al_equal(fname, "rt_r5_fdct8x8_hw")) {
    return xa_r5a_fdct8x8_ir(lbl);
  } else if (al_equal(fname, "rt_r5_vp8_lpf_hw")) {
    return xa_r5a_vp8_lpf_ir(lbl);
  } else {
    return nullptr;
  }
}

/// AArch64 VP8L pixel-stream decoder (`xa-r5a-vp8l-port-body`, inlined into `rt_w1r5_vp8l_dec_ext`).
/// Reloads >= 57 valid LSB-first bits of the VP8L stream at bit position q into bw.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_reload() {
  return sexp(
    al_sym("set!"),
    al_sym("bw"),
    sexp(
      al_sym("shr"),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("rp")),
        sexp(al_sym("shr"), al_sym("q"), int64_t{3})
      ),
      sexp(al_sym("and"), al_sym("q"), int64_t{7})
    )
  );
}

/// Looks up the 10-bit primary entry at table offset off into e, resolving a len==15 secondary link; e=0 on miss.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_look(auto off, auto is_b) {
  return al_quasiquote(sexp(
    al_sym("progn"),
    sexp(
      al_sym("set!"),
      al_sym("e"),
      sexp(
        al_sym("zext"),
        al_sym("i64"),
        sexp(
          al_sym("load"),
          al_sym("i32"),
          sexp(al_sym("i64->ptr"), al_sym("vt")),
          sexp(
            al_sym("+"),
            al_unquote(off),
            sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("bw"), int64_t{1023}), int64_t{2})
          )
        )
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("=="),
        sexp(
          al_sym("and"),
          al_unquote(al_if(al_truthy(is_b), [&]() { return sexp(al_sym("shr"), al_sym("e"), int64_t{8}); }, [&]() { return al_sym("e"); })),
          int64_t{15}
        ),
        int64_t{15}
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("sb"),
            al_sym("i64"),
            al_unquote(al_if(al_truthy(is_b), [&]() { return sexp(al_sym("and"), al_sym("e"), int64_t{7}); }, [&]() { return sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{4}), int64_t{7}); }))
          ),
          sexp(
            al_sym("ix"),
            al_sym("i64"),
            sexp(
              al_sym("+"),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("shr"),
                  al_sym("e"),
                  al_unquote((al_truthy(is_b) ? int64_t{12} : int64_t{8}))
                ),
                int64_t{65535}
              ),
              sexp(
                al_sym("and"),
                sexp(al_sym("shr"), al_sym("bw"), int64_t{10}),
                sexp(al_sym("-"), sexp(al_sym("shl"), int64_t{1}, al_sym("sb")), int64_t{1})
              )
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("<"), al_sym("sb"), int64_t{1}),
            sexp(al_sym(">"), al_sym("sb"), int64_t{5}),
            sexp(al_sym("u>="), al_sym("ix"), al_sym("sec_len"))
          ),
          sexp(al_sym("set!"), al_sym("e"), int64_t{0}),
          sexp(
            al_sym("set!"),
            al_sym("e"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i32"),
                sexp(al_sym("i64->ptr"), al_sym("secp")),
                sexp(al_sym("shl"), al_sym("ix"), int64_t{2})
              )
            )
          )
        )
      )
    )
  ));
}

/// Consumes the low `ln` bits of bw (advancing q by ln).
// local
[[nodiscard]] AlVal xa_r5a_vp8l_eat(auto ln) {
  return al_quasiquote(sexp(
    al_sym("let"),
    sexp(sexp(al_sym("k"), al_sym("i64"), al_unquote(ln))),
    sexp(al_sym("set!"), al_sym("q"), sexp(al_sym("+"), al_sym("q"), al_sym("k"))),
    sexp(al_sym("set!"), al_sym("bw"), sexp(al_sym("shr"), al_sym("bw"), al_sym("k")))
  ));
}

/// Reads RFC 9649 prefix symbol `code` (0..39) extra bits into v (unsigned < 4 guard; reloads bw at q first when rl).
// local
[[nodiscard]] AlVal xa_r5a_vp8l_prefix(auto code, auto v, auto rl) {
  return al_quasiquote(sexp(
    al_sym("if"),
    sexp(al_sym("u<"), al_unquote(code), int64_t{4}),
    sexp(al_sym("set!"), al_unquote(v), sexp(al_sym("+"), al_unquote(code), int64_t{1})),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("eb"),
          al_sym("i64"),
          sexp(al_sym("shr"), sexp(al_sym("-"), al_unquote(code), int64_t{2}), int64_t{1})
        )
      ),
      al_unquote(al_if(al_truthy(rl), [&]() { return xa_r5a_vp8l_reload(); }, [&]() { return sexp(al_sym("progn")); })),
      sexp(
        al_sym("set!"),
        al_unquote(v),
        sexp(
          al_sym("+"),
          sexp(
            al_sym("+"),
            sexp(
              al_sym("shl"),
              sexp(al_sym("+"), int64_t{2}, sexp(al_sym("and"), al_unquote(code), int64_t{1})),
              al_sym("eb")
            ),
            sexp(
              al_sym("and"),
              al_sym("bw"),
              sexp(al_sym("-"), sexp(al_sym("shl"), int64_t{1}, al_sym("eb")), int64_t{1})
            )
          ),
          int64_t{1}
        )
      ),
      al_unquote(xa_r5a_vp8l_eat(al_sym("eb")))
    )
  ));
}

/// Stores literal ARGB px at pixel i, updates the color cache, and commits p=q, i+=1.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_emit() {
  return sexp(
    al_sym("progn"),
    sexp(
      al_sym("store"),
      al_sym("i32"),
      sexp(al_sym("i64->ptr"), al_sym("dp")),
      sexp(al_sym("shl"), al_sym("i"), int64_t{2}),
      sexp(al_sym("trunc"), al_sym("i32"), al_sym("px"))
    ),
    sexp(
      al_sym("if"),
      sexp(al_sym(">"), al_sym("cb"), int64_t{0}),
      sexp(
        al_sym("store"),
        al_sym("i32"),
        sexp(al_sym("i64->ptr"), al_sym("ccp")),
        sexp(
          al_sym("shl"),
          sexp(
            al_sym("shr"),
            sexp(
              al_sym("and"),
              sexp(al_sym("*"), al_sym("px"), int64_t{506832829}),
              int64_t{4294967295LL}
            ),
            al_sym("ccsh")
          ),
          int64_t{2}
        ),
        sexp(al_sym("trunc"), al_sym("i32"), al_sym("px"))
      )
    ),
    sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
    sexp(al_sym("set!"), al_sym("p"), al_sym("q"))
  );
}

/// Copies ml pixels from distance dist (with color-cache inserts), or sets status -10 on invalid back-reference.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_lz77() {
  return sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("u>"), al_sym("dist"), al_sym("i")),
      sexp(al_sym("u>"), al_sym("ml"), sexp(al_sym("-"), al_sym("n"), al_sym("i")))
    ),
    sexp(al_sym("set!"), al_sym("st"), int64_t{-10}),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("k"), al_sym("i64"), int64_t{0})),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("k"), al_sym("ml")),
        sexp(
          al_sym("set!"),
          al_sym("px"),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i32"),
              sexp(al_sym("i64->ptr"), al_sym("dp")),
              sexp(
                al_sym("shl"),
                sexp(al_sym("-"), sexp(al_sym("+"), al_sym("i"), al_sym("k")), al_sym("dist")),
                int64_t{2}
              )
            )
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          sexp(al_sym("i64->ptr"), al_sym("dp")),
          sexp(al_sym("shl"), sexp(al_sym("+"), al_sym("i"), al_sym("k")), int64_t{2}),
          sexp(al_sym("trunc"), al_sym("i32"), al_sym("px"))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("cb"), int64_t{0}),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            sexp(al_sym("i64->ptr"), al_sym("ccp")),
            sexp(
              al_sym("shl"),
              sexp(
                al_sym("shr"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("*"), al_sym("px"), int64_t{506832829}),
                  int64_t{4294967295LL}
                ),
                al_sym("ccsh")
              ),
              int64_t{2}
            ),
            sexp(al_sym("trunc"), al_sym("i32"), al_sym("px"))
          )
        ),
        sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
      ),
      sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), al_sym("ml"))),
      sexp(al_sym("set!"), al_sym("p"), al_sym("q"))
    )
  );
}

/// Handles G symbol sym >= 256 (bw past G code): color-cache hit (sym >= 280) or LZ77 back-reference.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_copy() {
  return al_quasiquote(sexp(
    al_sym("if"),
    sexp(al_sym("u>="), al_sym("sym"), int64_t{280}),
    sexp(
      al_sym("if"),
      sexp(al_sym("u>="), sexp(al_sym("-"), al_sym("sym"), int64_t{280}), al_sym("cc_sz")),
      sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
      sexp(
        al_sym("progn"),
        sexp(
          al_sym("set!"),
          al_sym("px"),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i32"),
              sexp(al_sym("i64->ptr"), al_sym("ccp")),
              sexp(al_sym("shl"), sexp(al_sym("-"), al_sym("sym"), int64_t{280}), int64_t{2})
            )
          )
        ),
        al_unquote(xa_r5a_vp8l_emit())
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("lc"), al_sym("i64"), sexp(al_sym("-"), al_sym("sym"), int64_t{256})),
        sexp(al_sym("ml"), al_sym("i64"), int64_t{0}),
        sexp(al_sym("dc"), al_sym("i64"), int64_t{0}),
        sexp(al_sym("dv"), al_sym("i64"), int64_t{0}),
        sexp(al_sym("dist"), al_sym("i64"), int64_t{0})
      ),
      al_unquote(xa_r5a_vp8l_prefix(al_sym("lc"), al_sym("ml"), nullptr)),
      al_unquote(xa_r5a_vp8l_look(int64_t{16384}, nullptr)),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("e"), int64_t{0}),
        sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
        sexp(
          al_sym("progn"),
          sexp(
            al_sym("set!"),
            al_sym("dc"),
            sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{4}), int64_t{63})
          ),
          al_unquote(xa_r5a_vp8l_eat(sexp(al_sym("and"), al_sym("e"), int64_t{15}))),
          sexp(
            al_sym("if"),
            sexp(al_sym("u>="), al_sym("dc"), int64_t{40}),
            sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
            sexp(
              al_sym("progn"),
              al_unquote(xa_r5a_vp8l_prefix(al_sym("dc"), al_sym("dv"), true)),
              sexp(
                al_sym("if"),
                sexp(al_sym(">"), al_sym("dv"), int64_t{120}),
                sexp(al_sym("set!"), al_sym("dist"), sexp(al_sym("-"), al_sym("dv"), int64_t{120})),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("b"),
                      al_sym("i64"),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(
                          al_sym("load"),
                          al_sym("i8"),
                          sexp(al_sym("i64->ptr"), al_sym("pp")),
                          sexp(al_sym("-"), al_sym("dv"), int64_t{1})
                        )
                      )
                    )
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("dist"),
                    sexp(
                      al_sym("+"),
                      sexp(al_sym("*"), sexp(al_sym("shr"), al_sym("b"), int64_t{4}), al_sym("w")),
                      sexp(al_sym("-"), int64_t{8}, sexp(al_sym("and"), al_sym("b"), int64_t{15}))
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("<"), al_sym("dist"), int64_t{1}),
                    sexp(al_sym("set!"), al_sym("dist"), int64_t{1})
                  )
                )
              ),
              al_unquote(xa_r5a_vp8l_lz77())
            )
          )
        )
      )
    )
  ));
}

/// Decodes R (+4096), B (+8192) and A (+12288, after one reload) following literal green g and emits the pixel.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_rba() {
  return al_quasiquote(sexp(
    al_sym("progn"),
    al_unquote(xa_r5a_vp8l_look(int64_t{4096}, nullptr)),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("e"), int64_t{0}),
      sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("r"),
            al_sym("i64"),
            sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{16}), int64_t{255})
          )
        ),
        al_unquote(xa_r5a_vp8l_eat(sexp(al_sym("and"), al_sym("e"), int64_t{15}))),
        al_unquote(xa_r5a_vp8l_look(int64_t{8192}, true)),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("e"), int64_t{0}),
          sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("b"), al_sym("i64"), sexp(al_sym("and"), al_sym("e"), int64_t{255}))),
            sexp(
              al_sym("set!"),
              al_sym("q"),
              sexp(
                al_sym("+"),
                al_sym("q"),
                sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{8}), int64_t{15})
              )
            ),
            al_unquote(xa_r5a_vp8l_reload()),
            al_unquote(xa_r5a_vp8l_look(int64_t{12288}, nullptr)),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("e"), int64_t{0}),
              sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("set!"),
                  al_sym("q"),
                  sexp(al_sym("+"), al_sym("q"), sexp(al_sym("and"), al_sym("e"), int64_t{15}))
                ),
                sexp(
                  al_sym("set!"),
                  al_sym("px"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("and"), al_sym("e"), int64_t{4278190080LL}),
                    sexp(
                      al_sym("or"),
                      sexp(al_sym("shl"), al_sym("r"), int64_t{16}),
                      sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("g"), int64_t{8}), al_sym("b"))
                    )
                  )
                ),
                al_unquote(xa_r5a_vp8l_emit())
              )
            )
          )
        )
      )
    )
  ));
}

/// Mode 1 (G-only + const RBA) and mode 2 (four 10-bit channel tables) pixel body.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_m12() {
  return al_quasiquote(sexp(
    al_sym("progn"),
    al_unquote(xa_r5a_vp8l_look(int64_t{0}, nullptr)),
    sexp(
      al_sym("if"),
      sexp(al_sym("=="), al_sym("e"), int64_t{0}),
      sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
      sexp(
        al_sym("progn"),
        sexp(
          al_sym("set!"),
          al_sym("sym"),
          sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{4}), int64_t{4095})
        ),
        al_unquote(xa_r5a_vp8l_eat(sexp(al_sym("and"), al_sym("e"), int64_t{15}))),
        sexp(
          al_sym("if"),
          sexp(al_sym("u>="), al_sym("sym"), int64_t{256}),
          al_unquote(xa_r5a_vp8l_copy()),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("g"), al_sym("i64"), al_sym("sym"))),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("mode"), int64_t{1}),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("set!"),
                  al_sym("px"),
                  sexp(al_sym("or"), al_sym("cpx"), sexp(al_sym("shl"), al_sym("g"), int64_t{8}))
                ),
                al_unquote(xa_r5a_vp8l_emit())
              ),
              al_unquote(xa_r5a_vp8l_rba())
            )
          )
        )
      )
    )
  ));
}

/// Mode 0 (fused G+R at +0, R at +4096, B + const alpha at +8192) pixel body (guards sym >= 256 & primary-only R fusion).
// local
[[nodiscard]] AlVal xa_r5a_vp8l_m0() {
  return al_quasiquote(sexp(
    al_sym("progn"),
    sexp(
      al_sym("set!"),
      al_sym("e"),
      sexp(
        al_sym("zext"),
        al_sym("i64"),
        sexp(
          al_sym("load"),
          al_sym("i32"),
          sexp(al_sym("i64->ptr"), al_sym("vt")),
          sexp(al_sym("shl"), sexp(al_sym("and"), al_sym("bw"), int64_t{1023}), int64_t{2})
        )
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("g"), al_sym("i64"), int64_t{-1}),
        sexp(al_sym("r"), al_sym("i64"), int64_t{-1}),
        sexp(al_sym("sec"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym("u<"), al_sym("e"), int64_t{16777216}),
          sexp(al_sym("=="), sexp(al_sym("and"), al_sym("e"), int64_t{15}), int64_t{15})
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("sb"),
              al_sym("i64"),
              sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{4}), int64_t{7})
            ),
            sexp(
              al_sym("ix"),
              al_sym("i64"),
              sexp(
                al_sym("+"),
                sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{8}), int64_t{65535}),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("shr"), al_sym("bw"), int64_t{10}),
                  sexp(al_sym("-"), sexp(al_sym("shl"), int64_t{1}, al_sym("sb")), int64_t{1})
                )
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("sec"), int64_t{1}),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("<"), al_sym("sb"), int64_t{1}),
              sexp(al_sym(">"), al_sym("sb"), int64_t{5}),
              sexp(al_sym("u>="), al_sym("ix"), al_sym("sec_len"))
            ),
            sexp(al_sym("set!"), al_sym("e"), int64_t{0}),
            sexp(
              al_sym("set!"),
              al_sym("e"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i32"),
                  sexp(al_sym("i64->ptr"), al_sym("secp")),
                  sexp(al_sym("shl"), al_sym("ix"), int64_t{2})
                )
              )
            )
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("e"), int64_t{0}),
        sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("e"), int64_t{2147483648LL}), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("set!"),
              al_sym("sym"),
              sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{4}), int64_t{4095})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("u<"), al_sym("sym"), int64_t{256}),
              sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
              sexp(
                al_sym("progn"),
                al_unquote(xa_r5a_vp8l_eat(sexp(al_sym("and"), al_sym("e"), int64_t{15}))),
                al_unquote(xa_r5a_vp8l_copy())
              )
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("set!"),
              al_sym("g"),
              sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{8}), int64_t{255})
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("=="), al_sym("sec"), int64_t{0}),
                sexp(al_sym("u>="), al_sym("e"), int64_t{16777216})
              ),
              sexp(
                al_sym("set!"),
                al_sym("r"),
                sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{16}), int64_t{255})
              )
            ),
            al_unquote(xa_r5a_vp8l_eat(sexp(al_sym("and"), al_sym("e"), int64_t{15}))),
            sexp(
              al_sym("if"),
              sexp(al_sym("<"), al_sym("r"), int64_t{0}),
              sexp(
                al_sym("progn"),
                al_unquote(xa_r5a_vp8l_look(int64_t{4096}, nullptr)),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("e"), int64_t{0}),
                  sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("set!"),
                      al_sym("r"),
                      sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{16}), int64_t{255})
                    ),
                    al_unquote(xa_r5a_vp8l_eat(sexp(al_sym("and"), al_sym("e"), int64_t{15})))
                  )
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("r"), int64_t{0}),
              sexp(
                al_sym("progn"),
                al_unquote(xa_r5a_vp8l_look(int64_t{8192}, true)),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("e"), int64_t{0}),
                  sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("set!"),
                      al_sym("q"),
                      sexp(
                        al_sym("+"),
                        al_sym("q"),
                        sexp(al_sym("and"), sexp(al_sym("shr"), al_sym("e"), int64_t{8}), int64_t{15})
                      )
                    ),
                    sexp(
                      al_sym("set!"),
                      al_sym("px"),
                      sexp(
                        al_sym("or"),
                        sexp(al_sym("and"), al_sym("e"), int64_t{4278190335LL}),
                        sexp(
                          al_sym("or"),
                          sexp(al_sym("shl"), al_sym("r"), int64_t{16}),
                          sexp(al_sym("shl"), al_sym("g"), int64_t{8})
                        )
                      )
                    ),
                    al_unquote(xa_r5a_vp8l_emit())
                  )
                )
              )
            )
          )
        )
      )
    )
  ));
}

/// Selects the prefix group and run end for pixel i, or sets st=1 at image end / st=2 on bad gid.
// local
[[nodiscard]] AlVal xa_r5a_vp8l_tile() {
  return sexp(
    al_sym("if"),
    sexp(al_sym("u>="), al_sym("i"), al_sym("n")),
    sexp(al_sym("set!"), al_sym("st"), int64_t{1}),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("y"), al_sym("i64"), sexp(al_sym("udiv"), al_sym("i"), al_sym("w"))),
        sexp(
          al_sym("x"),
          al_sym("i64"),
          sexp(al_sym("-"), al_sym("i"), sexp(al_sym("*"), al_sym("y"), al_sym("w")))
        ),
        sexp(al_sym("gid"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("sh"), int64_t{0}),
        sexp(al_sym("set!"), al_sym("tend"), al_sym("n")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("xe"),
              al_sym("i64"),
              sexp(
                al_sym("shl"),
                sexp(al_sym("+"), sexp(al_sym("shr"), al_sym("x"), al_sym("sh")), int64_t{1}),
                al_sym("sh")
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("gid"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i32"),
                sexp(al_sym("i64->ptr"), al_sym("pp")),
                sexp(
                  al_sym("+"),
                  al_sym("moff"),
                  sexp(
                    al_sym("shl"),
                    sexp(
                      al_sym("+"),
                      sexp(al_sym("*"), sexp(al_sym("shr"), al_sym("y"), al_sym("sh")), al_sym("stride")),
                      sexp(al_sym("shr"), al_sym("x"), al_sym("sh"))
                    ),
                    int64_t{2}
                  )
                )
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("tend"),
            sexp(
              al_sym("+"),
              sexp(al_sym("-"), al_sym("i"), al_sym("x")),
              sexp(
                al_sym("if"),
                sexp(al_sym("u<"), al_sym("xe"), al_sym("w")),
                al_sym("xe"),
                al_sym("w")
              )
            )
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>="), al_sym("gid"), al_sym("cnt")),
        sexp(al_sym("set!"), al_sym("st"), int64_t{2}),
        sexp(
          al_sym("progn"),
          sexp(
            al_sym("set!"),
            al_sym("mode"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i32"),
                sexp(al_sym("i64->ptr"), al_sym("pp")),
                sexp(al_sym("+"), int64_t{128}, sexp(al_sym("shl"), al_sym("gid"), int64_t{3}))
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("cpx"),
            sexp(
              al_sym("zext"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i32"),
                sexp(al_sym("i64->ptr"), al_sym("pp")),
                sexp(al_sym("+"), int64_t{132}, sexp(al_sym("shl"), al_sym("gid"), int64_t{3}))
              )
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("vt"),
            sexp(
              al_sym("+"),
              al_sym("pp"),
              sexp(al_sym("+"), al_sym("vtabs_off"), sexp(al_sym("*"), al_sym("gid"), int64_t{20480}))
            )
          )
        )
      )
    )
  );
}

/// Inlined AArch64 VP8L pixel-stream decoder body for `rt_w1r5_vp8l_dec_ext` (zero dead x86-64 template stub).
[[nodiscard]] AlVal xa_r5a_vp8l_port_body() {
  return al_quasiquote(sexp(
    al_sym("let*"),
    sexp(
      sexp(al_sym("stp"), al_sym("i64"), sexp(al_sym("+"), al_sym("dp"), al_sym("st_off"))),
      sexp(al_sym("p"), al_sym("i64"), al_sym("p0")),
      sexp(al_sym("i"), al_sym("i64"), al_sym("i0")),
      sexp(al_sym("n"), al_sym("i64"), al_sym("n0")),
      sexp(al_sym("cb"), al_sym("i64"), al_sym("cb0")),
      sexp(al_sym("w"), al_sym("i64"), al_sym("w0")),
      sexp(al_sym("sh"), al_sym("i64"), al_sym("sh0")),
      sexp(al_sym("stride"), al_sym("i64"), al_sym("str0")),
      sexp(
        al_sym("sec_len"),
        al_sym("i64"),
        sexp(
          al_sym("shr"),
          sexp(
            al_sym("-"),
            al_sym("plen"),
            sexp(al_sym("+"), al_sym("vtabs_off"), sexp(al_sym("*"), al_sym("cnt"), int64_t{20480}))
          ),
          int64_t{2}
        )
      ),
      sexp(
        al_sym("secp"),
        al_sym("i64"),
        sexp(
          al_sym("+"),
          al_sym("pp"),
          sexp(al_sym("+"), al_sym("vtabs_off"), sexp(al_sym("*"), al_sym("cnt"), int64_t{20480}))
        )
      ),
      sexp(
        al_sym("ccp"),
        al_sym("i64"),
        sexp(al_sym("+"), al_sym("dp"), sexp(al_sym("shl"), al_sym("n"), int64_t{2}))
      ),
      sexp(al_sym("ccsh"), al_sym("i64"), sexp(al_sym("-"), int64_t{32}, al_sym("cb"))),
      sexp(
        al_sym("safe"),
        al_sym("i64"),
        sexp(al_sym("shl"), sexp(al_sym("-"), al_sym("send"), int64_t{16}), int64_t{3})
      ),
      sexp(al_sym("st"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("tend"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("mode"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("cpx"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("vt"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("q"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("bw"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("e"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("sym"), al_sym("i64"), int64_t{0}),
      sexp(al_sym("px"), al_sym("i64"), int64_t{0})
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("=="), al_sym("st"), int64_t{0}),
      sexp(
        al_sym("if"),
        sexp(al_sym("u>="), al_sym("i"), al_sym("tend")),
        al_unquote(xa_r5a_vp8l_tile()),
        sexp(
          al_sym("if"),
          sexp(al_sym("u>"), al_sym("p"), al_sym("safe")),
          sexp(al_sym("set!"), al_sym("st"), int64_t{1}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("set!"), al_sym("q"), al_sym("p")),
            al_unquote(xa_r5a_vp8l_reload()),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("mode"), int64_t{0}),
              al_unquote(xa_r5a_vp8l_m0()),
              al_unquote(xa_r5a_vp8l_m12())
            )
          )
        )
      )
    ),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("y"), al_sym("i64"), sexp(al_sym("udiv"), al_sym("i"), al_sym("w")))),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("stp")),
        int64_t{0},
        al_sym("p")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("stp")),
        int64_t{8},
        al_sym("i")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("stp")),
        int64_t{16},
        sexp(al_sym("-"), al_sym("i"), sexp(al_sym("*"), al_sym("y"), al_sym("w")))
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("stp")),
        int64_t{24},
        al_sym("y")
      ),
      sexp(
        al_sym("store"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("stp")),
        int64_t{72},
        al_sym("st")
      )
    )
  ));
}


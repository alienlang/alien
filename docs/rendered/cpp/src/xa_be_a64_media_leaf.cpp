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
template <typename... Args> inline AlVal sexp(Args&&...) { return {}; }
template <typename T> using al_list_decay_t = std::conditional_t<std::is_same_v<std::decay_t<T>, const char*>, std::string, std::decay_t<T>>;
template <typename... Args> struct al_list_elem { using type = void; };
template <typename T, typename... Rest> struct al_list_elem<T, Rest...> { using type = std::conditional_t<(std::is_same_v<al_list_decay_t<T>, al_list_decay_t<Rest>> && ...), al_list_decay_t<T>, void>; };
template <typename... Args> inline auto al_list(Args&&... xs) {  // same-typed elements build a real vector
  using E = typename al_list_elem<Args...>::type;
  if constexpr (std::is_void_v<E>) { ((void)xs, ...); return AlVal{}; }
  else return std::vector<E>{E(std::forward<Args>(xs))...};
}
inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }
template <typename A, typename B> inline auto al_shl(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a)) << (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL));
  } else { (void)a; (void)b; return AlVal{}; }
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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}

/// Encode a 3-register ARMv8 instruction word `(base | rm<<16 | rn<<5 | rd)` as `(raw-u32 w)`.
// local
[[nodiscard]] AlVal xa_r4a_r3(auto base, auto rd, auto rn, auto rm) {
  return al_list(
    al_sym("raw-u32"),
    (base | (al_shl(rm, int64_t{16}) | (al_shl(rn, int64_t{5}) | rd)))
  );
}

/// Encode a 2-register ARMv8 instruction word `(base | rn<<5 | rd)` as `(raw-u32 w)`.
// local
[[nodiscard]] AlVal xa_r4a_r2(auto base, auto rd, auto rn) {
  return al_list(al_sym("raw-u32"), (base | (al_shl(rn, int64_t{5}) | rd)));
}

/// Emit one NEON 16B/iter byte-op loop onto reversed accumulator `acc` (x1=dst, x2=a, x3=b, x4=cnt16).
// local
[[nodiscard]] AlVal xa_r4a_byte_op_arm(auto acc, auto lhead, auto ins, auto ldone) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(al_list(al_sym("lbl"), lhead), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{0}, int64_t{2}), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{1}, int64_t{3}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(ins, _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(xa_r4a_r2(int64_t{1015088128}, int64_t{0}, int64_t{1}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("sub-i"), int64_t{4}, int64_t{4}, int64_t{16}), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(al_list(al_sym("cbnz"), int64_t{4}, lhead), _x_th_7);
  return al_cons(al_list(al_sym("b"), ldone), _x_th_8);
}

/// Emit `rt_r4_byte_op_hw(x0=op, x1=dst, x2=a, x3=b, x4=cnt16, x5=mode) -> x0=0`.
// local
[[nodiscard]] AlVal xa_r4a_byte_op_ir(auto lbl) {
  const auto a0 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{0}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr4b_0"), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{1}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr4b_1"), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{2}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr4b_2"), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{3}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr4b_3"), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("cmp-i"), int64_t{0}, int64_t{4}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr4b_4"), _x_th_10);
    return al_cons(sexp(al_sym("b"), ".Lr4b_5"), _x_th_11);
  }();
  const auto a1 = xa_r4a_byte_op_arm(
    a0,
    ".Lr4b_0",
    sexp(al_sym("v-add"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{1}),
    ".Lr4b_done"
  );
  const auto a2 = xa_r4a_byte_op_arm(
    a1,
    ".Lr4b_1",
    sexp(al_sym("v-sub"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{1}),
    ".Lr4b_done"
  );
  const auto a3 = xa_r4a_byte_op_arm(
    a2,
    ".Lr4b_2",
    xa_r4a_r3(int64_t{1847591936}, int64_t{0}, int64_t{0}, int64_t{1}),
    ".Lr4b_done"
  );
  const auto a4 = xa_r4a_byte_op_arm(
    a3,
    ".Lr4b_3",
    xa_r4a_r3(int64_t{1847620608}, int64_t{0}, int64_t{0}, int64_t{1}),
    ".Lr4b_done"
  );
  const auto a5 = xa_r4a_byte_op_arm(
    a4,
    ".Lr4b_4",
    xa_r4a_r3(int64_t{1847618560}, int64_t{0}, int64_t{0}, int64_t{1}),
    ".Lr4b_done"
  );
  const auto a6 = xa_r4a_byte_op_arm(
    a5,
    ".Lr4b_5",
    xa_r4a_r3(int64_t{1847616512}, int64_t{0}, int64_t{0}, int64_t{1}),
    ".Lr4b_done"
  );
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a6;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("lbl"), ".Lr4b_done"), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}), _x_th_3);
    return al_cons(sexp(al_sym("ret")), _x_th_4);
  }());
}

/// Emit `rt_r4_swizzle4_hw(x0=dst, x1=src, x2=perm, x3=cnt_px4, x4=mode) -> x0=0`.
/// Builds 16B TBL index mask (`[sp..sp+15]`) and OR-0xff mask (`[sp+16..sp+31]`), then runs NEON 4 px/iter.
// local
[[nodiscard]] AlVal xa_r4a_swizzle4_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("add-i"), int64_t{17}, int64_t{31}, int64_t{0}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("movz"), int64_t{5}, int64_t{0}, int64_t{0}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("lbl"), ".Lr4sw_m"), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ubfm"), int64_t{6}, int64_t{5}, int64_t{0}, int64_t{1}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{6}, int64_t{6}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{7}, int64_t{6}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("lsrv"), int64_t{8}, int64_t{2}, int64_t{7}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("ubfm"), int64_t{8}, int64_t{8}, int64_t{0}, int64_t{2}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("ubfm"), int64_t{9}, int64_t{5}, int64_t{2}, int64_t{63}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("ubfm"), int64_t{9}, int64_t{9}, int64_t{62}, int64_t{61}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("cmp-i"), int64_t{8}, int64_t{4}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("bcond"), "ge", ".Lr4sw_c"), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("add-r"), int64_t{8}, int64_t{8}, int64_t{9}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("add-r"), int64_t{10}, int64_t{17}, int64_t{5}), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("str-b"), int64_t{8}, int64_t{10}, int64_t{0}), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("str-b"), int64_t{31}, int64_t{10}, int64_t{16}), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("b"), ".Lr4sw_n"), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("lbl"), ".Lr4sw_c"), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("movz"), int64_t{11}, int64_t{255}, int64_t{0}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("add-r"), int64_t{10}, int64_t{17}, int64_t{5}), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("str-b"), int64_t{11}, int64_t{10}, int64_t{0}), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("cmp-i"), int64_t{8}, int64_t{5}), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr4sw_ff"), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("str-b"), int64_t{31}, int64_t{10}, int64_t{16}), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("b"), ".Lr4sw_n"), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("lbl"), ".Lr4sw_ff"), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("str-b"), int64_t{11}, int64_t{10}, int64_t{16}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("lbl"), ".Lr4sw_n"), _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("add-i"), int64_t{5}, int64_t{5}, int64_t{1}), _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("cmp-i"), int64_t{5}, int64_t{16}), _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr4sw_m"), _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("ldr-q"), int64_t{1}, int64_t{31}, int64_t{0}), _x_th_33);
    [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("ldr-q"), int64_t{2}, int64_t{31}, int64_t{16}), _x_th_34);
    [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("lbl"), ".Lr4sw_lp"), _x_th_35);
    [[maybe_unused]] const auto _x_th_37 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{0}, int64_t{1}), _x_th_36);
    [[maybe_unused]] const auto _x_th_38 = al_cons(xa_r4a_r3(int64_t{1308622848}, int64_t{0}, int64_t{0}, int64_t{1}), _x_th_37);
    [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("v-orr"), al_sym("b16"), int64_t{0}, int64_t{0}, int64_t{2}), _x_th_38);
    [[maybe_unused]] const auto _x_th_40 = al_cons(xa_r4a_r2(int64_t{1015088128}, int64_t{0}, int64_t{0}), _x_th_39);
    [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("sub-i"), int64_t{3}, int64_t{3}, int64_t{4}), _x_th_40);
    [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("cbnz"), int64_t{3}, ".Lr4sw_lp"), _x_th_41);
    [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{32}), _x_th_42);
    [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_43);
    [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}), _x_th_44);
    return al_cons(sexp(al_sym("ret")), _x_th_45);
  }());
}

/// Emit `rt_r4_deinterleave_hw(x0=dst, x1=dstr, x2=src, x3=ch, x4=cnt16, x5=mode) -> x0=0`.
/// Native ARMv8 NEON `ld2`/`ld3`/`ld4` 16 pixels/iter.
// local
[[nodiscard]] AlVal xa_r4a_deinterleave_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{0}, int64_t{1}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{6}, int64_t{1}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("add-r"), int64_t{8}, int64_t{7}, int64_t{1}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("cmp-i"), int64_t{3}, int64_t{2}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr4d_2"), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("cmp-i"), int64_t{3}, int64_t{3}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr4d_3"), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("lbl"), ".Lr4d_4"), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(xa_r4a_r2(int64_t{1289682944}, int64_t{0}, int64_t{2}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(xa_r4a_r2(int64_t{1015088128}, int64_t{0}, int64_t{0}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(xa_r4a_r2(int64_t{1015088128}, int64_t{1}, int64_t{6}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(xa_r4a_r2(int64_t{1015088128}, int64_t{2}, int64_t{7}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(xa_r4a_r2(int64_t{1015088128}, int64_t{3}, int64_t{8}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("sub-i"), int64_t{4}, int64_t{4}, int64_t{16}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("cbnz"), int64_t{4}, ".Lr4d_4"), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("b"), ".Lr4d_ok"), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("lbl"), ".Lr4d_2"), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(xa_r4a_r2(int64_t{1289715712}, int64_t{0}, int64_t{2}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(xa_r4a_r2(int64_t{1015088128}, int64_t{0}, int64_t{0}), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(xa_r4a_r2(int64_t{1015088128}, int64_t{1}, int64_t{6}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("sub-i"), int64_t{4}, int64_t{4}, int64_t{16}), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("cbnz"), int64_t{4}, ".Lr4d_2"), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("b"), ".Lr4d_ok"), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("lbl"), ".Lr4d_3"), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(xa_r4a_r2(int64_t{1289699328}, int64_t{0}, int64_t{2}), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(xa_r4a_r2(int64_t{1015088128}, int64_t{0}, int64_t{0}), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(xa_r4a_r2(int64_t{1015088128}, int64_t{1}, int64_t{6}), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(xa_r4a_r2(int64_t{1015088128}, int64_t{2}, int64_t{7}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("sub-i"), int64_t{4}, int64_t{4}, int64_t{16}), _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("cbnz"), int64_t{4}, ".Lr4d_3"), _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("lbl"), ".Lr4d_ok"), _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}), _x_th_33);
    return al_cons(sexp(al_sym("ret")), _x_th_34);
  }());
}

/// Emit `rt_r4_interleave_hw(x0=dst, x1=src, x2=sstr, x3=ch, x4=cnt16, x5=mode) -> x0=0`.
/// Native ARMv8 NEON `st2`/`st3`/`st4` 16 pixels/iter.
// local
[[nodiscard]] AlVal xa_r4a_interleave_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("add-r"), int64_t{6}, int64_t{1}, int64_t{2}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("add-r"), int64_t{7}, int64_t{6}, int64_t{2}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("add-r"), int64_t{8}, int64_t{7}, int64_t{2}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("cmp-i"), int64_t{3}, int64_t{2}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr4i_2"), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("cmp-i"), int64_t{3}, int64_t{3}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr4i_3"), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("lbl"), ".Lr4i_4"), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{0}, int64_t{1}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{1}, int64_t{6}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{2}, int64_t{7}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{3}, int64_t{8}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(xa_r4a_r2(int64_t{1285488640}, int64_t{0}, int64_t{0}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("sub-i"), int64_t{4}, int64_t{4}, int64_t{16}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("cbnz"), int64_t{4}, ".Lr4i_4"), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("b"), ".Lr4i_ok"), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("lbl"), ".Lr4i_2"), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{0}, int64_t{1}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{1}, int64_t{6}), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(xa_r4a_r2(int64_t{1285521408}, int64_t{0}, int64_t{0}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("sub-i"), int64_t{4}, int64_t{4}, int64_t{16}), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("cbnz"), int64_t{4}, ".Lr4i_2"), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("b"), ".Lr4i_ok"), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("lbl"), ".Lr4i_3"), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{0}, int64_t{1}), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{1}, int64_t{6}), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{2}, int64_t{7}), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(xa_r4a_r2(int64_t{1285505024}, int64_t{0}, int64_t{0}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("sub-i"), int64_t{4}, int64_t{4}, int64_t{16}), _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("cbnz"), int64_t{4}, ".Lr4i_3"), _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("lbl"), ".Lr4i_ok"), _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}), _x_th_33);
    return al_cons(sexp(al_sym("ret")), _x_th_34);
  }());
}

/// Emit NEON lane-loader for `rt_r4_macc_u8_hw`: loads 16 u8s from `[x9]` with stride `x10` into `v16`.
// local
[[nodiscard]] AlVal xa_r4a_macc_load(auto acc) {
  [[maybe_unused]] const auto _x_th_1 = acc;
  [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("cmp-i"), int64_t{10}, int64_t{1}), _x_th_1);
  [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr4m_s1"), _x_th_2);
  [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("add-i"), int64_t{11}, int64_t{10}, int64_t{4}), _x_th_3);
  [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("cbz"), int64_t{11}, ".Lr4m_sm4"), _x_th_4);
  [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("add-i"), int64_t{11}, int64_t{10}, int64_t{2}), _x_th_5);
  [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("cbz"), int64_t{11}, ".Lr4m_sm2"), _x_th_6);
  [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("cmp-i"), int64_t{10}, int64_t{0}), _x_th_7);
  [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr4m_s0"), _x_th_8);
  [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("cmp-i"), int64_t{10}, int64_t{2}), _x_th_9);
  [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr4m_s2"), _x_th_10);
  [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("cmp-i"), int64_t{10}, int64_t{3}), _x_th_11);
  [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("bcond"), "eq", ".Lr4m_s3"), _x_th_12);
  [[maybe_unused]] const auto _x_th_14 = al_cons(xa_r4a_r2(int64_t{1289682944}, int64_t{16}, int64_t{9}), _x_th_13);
  [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("b"), ".Lr4m_ld"), _x_th_14);
  [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("lbl"), ".Lr4m_s1"), _x_th_15);
  [[maybe_unused]] const auto _x_th_17 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{16}, int64_t{9}), _x_th_16);
  [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("b"), ".Lr4m_ld"), _x_th_17);
  [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("lbl"), ".Lr4m_sm4"), _x_th_18);
  [[maybe_unused]] const auto _x_th_20 = al_cons(xa_r4a_r2(int64_t{1019282432}, int64_t{16}, int64_t{9}), _x_th_19);
  [[maybe_unused]] const auto _x_th_21 = al_cons(xa_r4a_r3(int64_t{1308622848}, int64_t{16}, int64_t{16}, int64_t{7}), _x_th_20);
  [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("b"), ".Lr4m_ld"), _x_th_21);
  [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("lbl"), ".Lr4m_sm2"), _x_th_22);
  [[maybe_unused]] const auto _x_th_24 = al_cons(xa_r4a_r2(int64_t{4232086528LL}, int64_t{16}, int64_t{9}), _x_th_23);
  [[maybe_unused]] const auto _x_th_25 = al_cons(xa_r4a_r3(int64_t{1308637184}, int64_t{16}, int64_t{16}, int64_t{16}), _x_th_24);
  [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("b"), ".Lr4m_ld"), _x_th_25);
  [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("lbl"), ".Lr4m_s0"), _x_th_26);
  [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("ldr-b"), int64_t{11}, int64_t{9}, int64_t{0}), _x_th_27);
  [[maybe_unused]] const auto _x_th_29 = al_cons(xa_r4a_r2(int64_t{1308691456}, int64_t{16}, int64_t{11}), _x_th_28);
  [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("b"), ".Lr4m_ld"), _x_th_29);
  [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("lbl"), ".Lr4m_s2"), _x_th_30);
  [[maybe_unused]] const auto _x_th_32 = al_cons(xa_r4a_r2(int64_t{1289715712}, int64_t{16}, int64_t{9}), _x_th_31);
  [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("b"), ".Lr4m_ld"), _x_th_32);
  [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("lbl"), ".Lr4m_s3"), _x_th_33);
  [[maybe_unused]] const auto _x_th_35 = al_cons(xa_r4a_r2(int64_t{1289699328}, int64_t{16}, int64_t{9}), _x_th_34);
  return al_cons(sexp(al_sym("lbl"), ".Lr4m_ld"), _x_th_35);
}

/// Emit `rt_r4_macc_u8_hw(x0=dst, x1=ptrs, x2=spec, x3=cnt16, x4=mode) -> x0=0`.
/// Unified 32-bit NEON `mla.4s` handling all |c_k| <= 65535 and all st_k in {0,1,2,3,4,-2,-4} at 16 B/iter.
// local
[[nodiscard]] AlVal xa_r4a_macc_u8_ir(auto lbl) {
  const auto a0 = xa_be_a64_emit_imm64_onto(
    int64_t{6},
    int64_t{1012760212052510728LL},
    xa_be_a64_emit_imm64_onto(
      int64_t{5},
      int64_t{434038829347897344LL},
      al_cons(sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{48}), al_list(al_list(al_sym("lbl"), lbl)))
    )
  );
  const auto a1 = [&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a0;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("add-i"), int64_t{17}, int64_t{31}, int64_t{0}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("str-x"), int64_t{5}, int64_t{31}, int64_t{32}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("str-x"), int64_t{6}, int64_t{31}, int64_t{40}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("ldr-q"), int64_t{7}, int64_t{31}, int64_t{32}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ldr-x"), int64_t{5}, int64_t{1}, int64_t{0}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("str-x"), int64_t{5}, int64_t{31}, int64_t{0}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("ldr-x"), int64_t{5}, int64_t{1}, int64_t{8}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("str-x"), int64_t{5}, int64_t{31}, int64_t{8}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("ldr-x"), int64_t{5}, int64_t{1}, int64_t{16}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("str-x"), int64_t{5}, int64_t{31}, int64_t{16}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("ldr-x"), int64_t{5}, int64_t{1}, int64_t{24}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("str-x"), int64_t{5}, int64_t{31}, int64_t{24}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("ldr-x"), int64_t{5}, int64_t{2}, int64_t{80}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(xa_r4a_r2(int64_t{1308888064}, int64_t{5}, int64_t{5}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("ldr-x"), int64_t{6}, int64_t{2}, int64_t{88}), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("sub-r"), int64_t{6}, int64_t{31}, int64_t{6}), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(xa_r4a_r2(int64_t{1308888064}, int64_t{6}, int64_t{6}), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("ldr-x"), int64_t{12}, int64_t{2}, int64_t{0}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("lbl"), ".Lr4m_out"), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("v-mov"), int64_t{0}, int64_t{5}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("v-mov"), int64_t{1}, int64_t{5}), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("v-mov"), int64_t{2}, int64_t{5}), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("v-mov"), int64_t{3}, int64_t{5}), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("movz"), int64_t{8}, int64_t{0}, int64_t{0}), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("lbl"), ".Lr4m_in"), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("ubfm"), int64_t{13}, int64_t{8}, int64_t{61}, int64_t{60}), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("add-r"), int64_t{14}, int64_t{17}, int64_t{13}), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("ldr-x"), int64_t{9}, int64_t{14}, int64_t{0}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("add-r"), int64_t{15}, int64_t{2}, int64_t{13}), _x_th_29);
    return al_cons(sexp(al_sym("ldr-x"), int64_t{10}, int64_t{15}, int64_t{48}), _x_th_30);
  }();
  const auto a2 = xa_r4a_macc_load(a1);
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = a2;
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("str-x"), int64_t{9}, int64_t{14}, int64_t{0}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("ldr-x"), int64_t{11}, int64_t{15}, int64_t{16}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(xa_r4a_r2(int64_t{1308888064}, int64_t{4}, int64_t{11}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{21}, int64_t{16}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(xa_r4a_r2(int64_t{1862837248}, int64_t{22}, int64_t{16}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(xa_r4a_r2(int64_t{789619712}, int64_t{17}, int64_t{21}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("v-mla"), al_sym("s4"), int64_t{0}, int64_t{17}, int64_t{4}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(xa_r4a_r2(int64_t{1863361536}, int64_t{18}, int64_t{21}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("v-mla"), al_sym("s4"), int64_t{1}, int64_t{18}, int64_t{4}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(xa_r4a_r2(int64_t{789619712}, int64_t{19}, int64_t{22}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("v-mla"), al_sym("s4"), int64_t{2}, int64_t{19}, int64_t{4}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(xa_r4a_r2(int64_t{1863361536}, int64_t{20}, int64_t{22}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("v-mla"), al_sym("s4"), int64_t{3}, int64_t{20}, int64_t{4}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("add-i"), int64_t{8}, int64_t{8}, int64_t{1}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("cmp-r"), int64_t{8}, int64_t{12}), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr4m_in"), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(xa_r4a_r3(int64_t{1319126016}, int64_t{0}, int64_t{0}, int64_t{6}), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(xa_r4a_r3(int64_t{1319126016}, int64_t{1}, int64_t{1}, int64_t{6}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(xa_r4a_r3(int64_t{1319126016}, int64_t{2}, int64_t{2}, int64_t{6}), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(xa_r4a_r3(int64_t{1319126016}, int64_t{3}, int64_t{3}, int64_t{6}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(xa_r4a_r2(int64_t{241256448}, int64_t{0}, int64_t{0}), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(xa_r4a_r2(int64_t{1314998272}, int64_t{0}, int64_t{1}), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(xa_r4a_r2(int64_t{241256448}, int64_t{2}, int64_t{2}), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(xa_r4a_r2(int64_t{1314998272}, int64_t{2}, int64_t{3}), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(xa_r4a_r2(int64_t{773924864}, int64_t{0}, int64_t{0}), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(xa_r4a_r2(int64_t{1847666688}, int64_t{0}, int64_t{2}), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(xa_r4a_r2(int64_t{1015088128}, int64_t{0}, int64_t{0}), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("sub-i"), int64_t{3}, int64_t{3}, int64_t{16}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("cbnz"), int64_t{3}, ".Lr4m_out"), _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = al_cons(sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{48}), _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = al_cons(sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}), _x_th_32);
    return al_cons(sexp(al_sym("ret")), _x_th_33);
  }());
}

/// Emit `rt_r4_resample_h_hw(x0=dst16, x1=src, x2=tidx, x3=tw, x4=toff, x5=params) -> x0=0`.
/// NEON ch==4 horizontal resampler with exact 64-bit `smlal`/`smlal2` accumulators + deterministic clamp_i32.
// local
[[nodiscard]] AlVal xa_r4a_resample_h_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("add-i"), int64_t{17}, int64_t{31}, int64_t{0}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("ldr-x"), int64_t{6}, int64_t{5}, int64_t{0}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("ldr-x"), int64_t{7}, int64_t{5}, int64_t{16}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ldr-x"), int64_t{8}, int64_t{5}, int64_t{24}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("ldr-x"), int64_t{9}, int64_t{5}, int64_t{32}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("movz"), int64_t{10}, int64_t{0}, int64_t{0}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("lbl"), ".Lr4rh_d"), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("cmp-r"), int64_t{10}, int64_t{6}), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr4rh_ok"), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("ubfm"), int64_t{11}, int64_t{10}, int64_t{61}, int64_t{60}), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("add-r"), int64_t{11}, int64_t{4}, int64_t{11}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("ldr-x"), int64_t{12}, int64_t{11}, int64_t{0}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("ldr-x"), int64_t{13}, int64_t{11}, int64_t{8}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("v-movi0"), int64_t{0}), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("v-movi0"), int64_t{1}), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("lbl"), ".Lr4rh_t"), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("cmp-r"), int64_t{12}, int64_t{13}), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr4rh_fin"), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("ubfm"), int64_t{14}, int64_t{12}, int64_t{61}, int64_t{60}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("add-r"), int64_t{15}, int64_t{2}, int64_t{14}), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("ldr-x"), int64_t{15}, int64_t{15}, int64_t{0}), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("ubfm"), int64_t{15}, int64_t{15}, int64_t{62}, int64_t{61}), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("add-r"), int64_t{15}, int64_t{1}, int64_t{15}), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(xa_r4a_r2(int64_t{3175088128LL}, int64_t{2}, int64_t{15}), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(xa_r4a_r2(int64_t{789095424}, int64_t{2}, int64_t{2}), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(xa_r4a_r2(int64_t{789619712}, int64_t{2}, int64_t{2}), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("add-r"), int64_t{15}, int64_t{3}, int64_t{14}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("ldr-x"), int64_t{15}, int64_t{15}, int64_t{0}), _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = al_cons(xa_r4a_r2(int64_t{1308888064}, int64_t{3}, int64_t{15}), _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = al_cons(xa_r4a_r3(int64_t{245399552}, int64_t{0}, int64_t{2}, int64_t{3}), _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = al_cons(xa_r4a_r3(int64_t{1319141376}, int64_t{1}, int64_t{2}, int64_t{3}), _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("add-i"), int64_t{12}, int64_t{12}, int64_t{1}), _x_th_33);
    [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("b"), ".Lr4rh_t"), _x_th_34);
    [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("lbl"), ".Lr4rh_fin"), _x_th_35);
    [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("str-q"), int64_t{0}, int64_t{31}, int64_t{0}), _x_th_36);
    [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("str-q"), int64_t{1}, int64_t{31}, int64_t{16}), _x_th_37);
    [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("movz"), int64_t{12}, int64_t{0}, int64_t{0}), _x_th_38);
    [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("lbl"), ".Lr4rh_c"), _x_th_39);
    [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("ubfm"), int64_t{14}, int64_t{12}, int64_t{61}, int64_t{60}), _x_th_40);
    [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("add-r"), int64_t{14}, int64_t{17}, int64_t{14}), _x_th_41);
    [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("ldr-x"), int64_t{15}, int64_t{14}, int64_t{0}), _x_th_42);
    [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("cbnz"), int64_t{7}, ".Lr4rh_div"), _x_th_43);
    [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("add-r"), int64_t{15}, int64_t{15}, int64_t{8}), _x_th_44);
    [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("asrv"), int64_t{15}, int64_t{15}, int64_t{9}), _x_th_45);
    [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("b"), ".Lr4rh_cl"), _x_th_46);
    [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("lbl"), ".Lr4rh_div"), _x_th_47);
    [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("ubfm"), int64_t{15}, int64_t{15}, int64_t{56}, int64_t{55}), _x_th_48);
    [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("add-r"), int64_t{15}, int64_t{15}, int64_t{8}), _x_th_49);
    [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("udiv"), int64_t{15}, int64_t{15}, int64_t{9}), _x_th_50);
    [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("lbl"), ".Lr4rh_cl"), _x_th_51);
    [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("movn"), int64_t{16}, int64_t{0}, int64_t{0}), _x_th_52);
    [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("ubfm"), int64_t{16}, int64_t{16}, int64_t{33}, int64_t{32}), _x_th_53);
    [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("cmp-r"), int64_t{15}, int64_t{16}), _x_th_54);
    [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("bcond"), "ge", ".Lr4rh_hi"), _x_th_55);
    [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("mov-rr"), int64_t{15}, int64_t{16}), _x_th_56);
    [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("lbl"), ".Lr4rh_hi"), _x_th_57);
    [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("movz"), int64_t{16}, int64_t{32767}, int64_t{1}), _x_th_58);
    [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("movk"), int64_t{16}, int64_t{65535}, int64_t{0}), _x_th_59);
    [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("cmp-r"), int64_t{15}, int64_t{16}), _x_th_60);
    [[maybe_unused]] const auto _x_th_62 = al_cons(sexp(al_sym("bcond"), "le", ".Lr4rh_st"), _x_th_61);
    [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("mov-rr"), int64_t{15}, int64_t{16}), _x_th_62);
    [[maybe_unused]] const auto _x_th_64 = al_cons(sexp(al_sym("lbl"), ".Lr4rh_st"), _x_th_63);
    [[maybe_unused]] const auto _x_th_65 = al_cons(sexp(al_sym("ubfm"), int64_t{14}, int64_t{10}, int64_t{62}, int64_t{61}), _x_th_64);
    [[maybe_unused]] const auto _x_th_66 = al_cons(sexp(al_sym("add-r"), int64_t{14}, int64_t{14}, int64_t{12}), _x_th_65);
    [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("ubfm"), int64_t{14}, int64_t{14}, int64_t{62}, int64_t{61}), _x_th_66);
    [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("add-r"), int64_t{14}, int64_t{0}, int64_t{14}), _x_th_67);
    [[maybe_unused]] const auto _x_th_69 = al_cons(sexp(al_sym("str-w"), int64_t{15}, int64_t{14}, int64_t{0}), _x_th_68);
    [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("add-i"), int64_t{12}, int64_t{12}, int64_t{1}), _x_th_69);
    [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("cmp-i"), int64_t{12}, int64_t{4}), _x_th_70);
    [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr4rh_c"), _x_th_71);
    [[maybe_unused]] const auto _x_th_73 = al_cons(sexp(al_sym("add-i"), int64_t{10}, int64_t{10}, int64_t{1}), _x_th_72);
    [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("b"), ".Lr4rh_d"), _x_th_73);
    [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("lbl"), ".Lr4rh_ok"), _x_th_74);
    [[maybe_unused]] const auto _x_th_76 = al_cons(sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{32}), _x_th_75);
    [[maybe_unused]] const auto _x_th_77 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_76);
    [[maybe_unused]] const auto _x_th_78 = al_cons(sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}), _x_th_77);
    return al_cons(sexp(al_sym("ret")), _x_th_78);
  }());
}

/// Emit `rt_r4_resample_v16_hw(x0=dst, x1=hbuf, x2=hstr, x3=tidx, x4=tw, x5=desc) -> x0=0`.
/// NEON vertical resampler with exact 64-bit `smlal`/`smlal2` accumulators for all i32 hbuf values.
// local
[[nodiscard]] AlVal xa_r4a_resample_v16_ir(auto lbl) {
  return al_reverse([&]() -> AlVal {
    [[maybe_unused]] const auto _x_th_1 = al_list(al_list(al_sym("lbl"), lbl));
    [[maybe_unused]] const auto _x_th_2 = al_cons(sexp(al_sym("sub-i"), int64_t{31}, int64_t{31}, int64_t{32}), _x_th_1);
    [[maybe_unused]] const auto _x_th_3 = al_cons(sexp(al_sym("add-i"), int64_t{17}, int64_t{31}, int64_t{0}), _x_th_2);
    [[maybe_unused]] const auto _x_th_4 = al_cons(sexp(al_sym("ldr-x"), int64_t{6}, int64_t{5}, int64_t{8}), _x_th_3);
    [[maybe_unused]] const auto _x_th_5 = al_cons(sexp(al_sym("ldr-x"), int64_t{7}, int64_t{5}, int64_t{32}), _x_th_4);
    [[maybe_unused]] const auto _x_th_6 = al_cons(sexp(al_sym("ldr-x"), int64_t{8}, int64_t{5}, int64_t{40}), _x_th_5);
    [[maybe_unused]] const auto _x_th_7 = al_cons(sexp(al_sym("ldr-x"), int64_t{9}, int64_t{5}, int64_t{48}), _x_th_6);
    [[maybe_unused]] const auto _x_th_8 = al_cons(sexp(al_sym("ldr-x"), int64_t{10}, int64_t{5}, int64_t{56}), _x_th_7);
    [[maybe_unused]] const auto _x_th_9 = al_cons(sexp(al_sym("movz"), int64_t{11}, int64_t{0}, int64_t{0}), _x_th_8);
    [[maybe_unused]] const auto _x_th_10 = al_cons(sexp(al_sym("lbl"), ".Lr4rv_k"), _x_th_9);
    [[maybe_unused]] const auto _x_th_11 = al_cons(sexp(al_sym("cmp-r"), int64_t{11}, int64_t{6}), _x_th_10);
    [[maybe_unused]] const auto _x_th_12 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr4rv_ok"), _x_th_11);
    [[maybe_unused]] const auto _x_th_13 = al_cons(sexp(al_sym("ldr-x"), int64_t{12}, int64_t{5}, int64_t{16}), _x_th_12);
    [[maybe_unused]] const auto _x_th_14 = al_cons(sexp(al_sym("ldr-x"), int64_t{13}, int64_t{5}, int64_t{24}), _x_th_13);
    [[maybe_unused]] const auto _x_th_15 = al_cons(sexp(al_sym("v-movi0"), int64_t{0}), _x_th_14);
    [[maybe_unused]] const auto _x_th_16 = al_cons(sexp(al_sym("v-movi0"), int64_t{1}), _x_th_15);
    [[maybe_unused]] const auto _x_th_17 = al_cons(sexp(al_sym("lbl"), ".Lr4rv_t"), _x_th_16);
    [[maybe_unused]] const auto _x_th_18 = al_cons(sexp(al_sym("cmp-r"), int64_t{12}, int64_t{13}), _x_th_17);
    [[maybe_unused]] const auto _x_th_19 = al_cons(sexp(al_sym("bcond"), "hs", ".Lr4rv_fin"), _x_th_18);
    [[maybe_unused]] const auto _x_th_20 = al_cons(sexp(al_sym("ubfm"), int64_t{14}, int64_t{12}, int64_t{61}, int64_t{60}), _x_th_19);
    [[maybe_unused]] const auto _x_th_21 = al_cons(sexp(al_sym("add-r"), int64_t{15}, int64_t{3}, int64_t{14}), _x_th_20);
    [[maybe_unused]] const auto _x_th_22 = al_cons(sexp(al_sym("ldr-x"), int64_t{15}, int64_t{15}, int64_t{0}), _x_th_21);
    [[maybe_unused]] const auto _x_th_23 = al_cons(sexp(al_sym("sub-r"), int64_t{15}, int64_t{15}, int64_t{7}), _x_th_22);
    [[maybe_unused]] const auto _x_th_24 = al_cons(sexp(al_sym("mul"), int64_t{15}, int64_t{15}, int64_t{2}), _x_th_23);
    [[maybe_unused]] const auto _x_th_25 = al_cons(sexp(al_sym("add-r"), int64_t{15}, int64_t{15}, int64_t{11}), _x_th_24);
    [[maybe_unused]] const auto _x_th_26 = al_cons(sexp(al_sym("ubfm"), int64_t{15}, int64_t{15}, int64_t{62}, int64_t{61}), _x_th_25);
    [[maybe_unused]] const auto _x_th_27 = al_cons(sexp(al_sym("add-r"), int64_t{15}, int64_t{1}, int64_t{15}), _x_th_26);
    [[maybe_unused]] const auto _x_th_28 = al_cons(sexp(al_sym("ldr-q"), int64_t{2}, int64_t{15}, int64_t{0}), _x_th_27);
    [[maybe_unused]] const auto _x_th_29 = al_cons(sexp(al_sym("add-r"), int64_t{15}, int64_t{4}, int64_t{14}), _x_th_28);
    [[maybe_unused]] const auto _x_th_30 = al_cons(sexp(al_sym("ldr-x"), int64_t{15}, int64_t{15}, int64_t{0}), _x_th_29);
    [[maybe_unused]] const auto _x_th_31 = al_cons(xa_r4a_r2(int64_t{1308888064}, int64_t{3}, int64_t{15}), _x_th_30);
    [[maybe_unused]] const auto _x_th_32 = al_cons(xa_r4a_r3(int64_t{245399552}, int64_t{0}, int64_t{2}, int64_t{3}), _x_th_31);
    [[maybe_unused]] const auto _x_th_33 = al_cons(xa_r4a_r3(int64_t{1319141376}, int64_t{1}, int64_t{2}, int64_t{3}), _x_th_32);
    [[maybe_unused]] const auto _x_th_34 = al_cons(sexp(al_sym("add-i"), int64_t{12}, int64_t{12}, int64_t{1}), _x_th_33);
    [[maybe_unused]] const auto _x_th_35 = al_cons(sexp(al_sym("b"), ".Lr4rv_t"), _x_th_34);
    [[maybe_unused]] const auto _x_th_36 = al_cons(sexp(al_sym("lbl"), ".Lr4rv_fin"), _x_th_35);
    [[maybe_unused]] const auto _x_th_37 = al_cons(sexp(al_sym("str-q"), int64_t{0}, int64_t{31}, int64_t{0}), _x_th_36);
    [[maybe_unused]] const auto _x_th_38 = al_cons(sexp(al_sym("str-q"), int64_t{1}, int64_t{31}, int64_t{16}), _x_th_37);
    [[maybe_unused]] const auto _x_th_39 = al_cons(sexp(al_sym("movz"), int64_t{12}, int64_t{0}, int64_t{0}), _x_th_38);
    [[maybe_unused]] const auto _x_th_40 = al_cons(sexp(al_sym("lbl"), ".Lr4rv_c"), _x_th_39);
    [[maybe_unused]] const auto _x_th_41 = al_cons(sexp(al_sym("ubfm"), int64_t{14}, int64_t{12}, int64_t{61}, int64_t{60}), _x_th_40);
    [[maybe_unused]] const auto _x_th_42 = al_cons(sexp(al_sym("add-r"), int64_t{14}, int64_t{17}, int64_t{14}), _x_th_41);
    [[maybe_unused]] const auto _x_th_43 = al_cons(sexp(al_sym("ldr-x"), int64_t{15}, int64_t{14}, int64_t{0}), _x_th_42);
    [[maybe_unused]] const auto _x_th_44 = al_cons(sexp(al_sym("add-r"), int64_t{15}, int64_t{15}, int64_t{9}), _x_th_43);
    [[maybe_unused]] const auto _x_th_45 = al_cons(sexp(al_sym("cbnz"), int64_t{8}, ".Lr4rv_div"), _x_th_44);
    [[maybe_unused]] const auto _x_th_46 = al_cons(sexp(al_sym("asrv"), int64_t{15}, int64_t{15}, int64_t{10}), _x_th_45);
    [[maybe_unused]] const auto _x_th_47 = al_cons(sexp(al_sym("b"), ".Lr4rv_cl"), _x_th_46);
    [[maybe_unused]] const auto _x_th_48 = al_cons(sexp(al_sym("lbl"), ".Lr4rv_div"), _x_th_47);
    [[maybe_unused]] const auto _x_th_49 = al_cons(sexp(al_sym("cmp-i"), int64_t{15}, int64_t{0}), _x_th_48);
    [[maybe_unused]] const auto _x_th_50 = al_cons(sexp(al_sym("bcond"), "gt", ".Lr4rv_dp"), _x_th_49);
    [[maybe_unused]] const auto _x_th_51 = al_cons(sexp(al_sym("movz"), int64_t{15}, int64_t{0}, int64_t{0}), _x_th_50);
    [[maybe_unused]] const auto _x_th_52 = al_cons(sexp(al_sym("b"), ".Lr4rv_cl"), _x_th_51);
    [[maybe_unused]] const auto _x_th_53 = al_cons(sexp(al_sym("lbl"), ".Lr4rv_dp"), _x_th_52);
    [[maybe_unused]] const auto _x_th_54 = al_cons(sexp(al_sym("udiv"), int64_t{15}, int64_t{15}, int64_t{10}), _x_th_53);
    [[maybe_unused]] const auto _x_th_55 = al_cons(sexp(al_sym("lbl"), ".Lr4rv_cl"), _x_th_54);
    [[maybe_unused]] const auto _x_th_56 = al_cons(sexp(al_sym("cmp-i"), int64_t{15}, int64_t{0}), _x_th_55);
    [[maybe_unused]] const auto _x_th_57 = al_cons(sexp(al_sym("bcond"), "ge", ".Lr4rv_hi"), _x_th_56);
    [[maybe_unused]] const auto _x_th_58 = al_cons(sexp(al_sym("movz"), int64_t{15}, int64_t{0}, int64_t{0}), _x_th_57);
    [[maybe_unused]] const auto _x_th_59 = al_cons(sexp(al_sym("lbl"), ".Lr4rv_hi"), _x_th_58);
    [[maybe_unused]] const auto _x_th_60 = al_cons(sexp(al_sym("cmp-i"), int64_t{15}, int64_t{255}), _x_th_59);
    [[maybe_unused]] const auto _x_th_61 = al_cons(sexp(al_sym("bcond"), "le", ".Lr4rv_st"), _x_th_60);
    [[maybe_unused]] const auto _x_th_62 = al_cons(sexp(al_sym("movz"), int64_t{15}, int64_t{255}, int64_t{0}), _x_th_61);
    [[maybe_unused]] const auto _x_th_63 = al_cons(sexp(al_sym("lbl"), ".Lr4rv_st"), _x_th_62);
    [[maybe_unused]] const auto _x_th_64 = al_cons(sexp(al_sym("add-r"), int64_t{14}, int64_t{11}, int64_t{12}), _x_th_63);
    [[maybe_unused]] const auto _x_th_65 = al_cons(sexp(al_sym("add-r"), int64_t{14}, int64_t{0}, int64_t{14}), _x_th_64);
    [[maybe_unused]] const auto _x_th_66 = al_cons(sexp(al_sym("str-b"), int64_t{15}, int64_t{14}, int64_t{0}), _x_th_65);
    [[maybe_unused]] const auto _x_th_67 = al_cons(sexp(al_sym("add-i"), int64_t{12}, int64_t{12}, int64_t{1}), _x_th_66);
    [[maybe_unused]] const auto _x_th_68 = al_cons(sexp(al_sym("cmp-i"), int64_t{12}, int64_t{4}), _x_th_67);
    [[maybe_unused]] const auto _x_th_69 = al_cons(sexp(al_sym("bcond"), "lo", ".Lr4rv_c"), _x_th_68);
    [[maybe_unused]] const auto _x_th_70 = al_cons(sexp(al_sym("add-i"), int64_t{11}, int64_t{11}, int64_t{4}), _x_th_69);
    [[maybe_unused]] const auto _x_th_71 = al_cons(sexp(al_sym("b"), ".Lr4rv_k"), _x_th_70);
    [[maybe_unused]] const auto _x_th_72 = al_cons(sexp(al_sym("lbl"), ".Lr4rv_ok"), _x_th_71);
    [[maybe_unused]] const auto _x_th_73 = al_cons(sexp(al_sym("add-i"), int64_t{31}, int64_t{31}, int64_t{32}), _x_th_72);
    [[maybe_unused]] const auto _x_th_74 = al_cons(sexp(al_sym("movz"), int64_t{0}, int64_t{0}, int64_t{0}), _x_th_73);
    [[maybe_unused]] const auto _x_th_75 = al_cons(sexp(al_sym("str-x"), int64_t{31}, int64_t{28}, int64_t{224}), _x_th_74);
    return al_cons(sexp(al_sym("ret")), _x_th_75);
  }());
}

/// Dispatch R4 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R4 leaf).
[[nodiscard]] AlVal xa_a64_r4_media_leaf_ir(auto fname, auto lbl) {
  if (al_equal(fname, "rt_r4_byte_op_hw")) {
    return xa_r4a_byte_op_ir(lbl);
  } else if (al_equal(fname, "rt_r4_swizzle4_hw")) {
    return xa_r4a_swizzle4_ir(lbl);
  } else if (al_equal(fname, "rt_r4_deinterleave_hw")) {
    return xa_r4a_deinterleave_ir(lbl);
  } else if (al_equal(fname, "rt_r4_interleave_hw")) {
    return xa_r4a_interleave_ir(lbl);
  } else if (al_equal(fname, "rt_r4_macc_u8_hw")) {
    return xa_r4a_macc_u8_ir(lbl);
  } else if (al_equal(fname, "rt_r4_resample_h_hw")) {
    return xa_r4a_resample_h_ir(lbl);
  } else if (al_equal(fname, "rt_r4_resample_v16_hw")) {
    return xa_r4a_resample_v16_ir(lbl);
  } else {
    return nullptr;
  }
}


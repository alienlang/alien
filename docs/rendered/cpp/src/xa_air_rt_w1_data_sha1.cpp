// [Alien pure view (cpp) | 9 fns, 0 structs | 0 effectful]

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
inline int64_t al_fx_wrap(uint64_t u) { return static_cast<int64_t>(u << 3) >> 3; }
template <typename A, typename B> inline auto al_shr(const A& a, const B& b) {
  using DA = std::decay_t<A>; using DB = std::decay_t<B>;
  if constexpr (std::is_integral_v<DA> && !std::is_same_v<DA, bool> && std::is_integral_v<DB> && !std::is_same_v<DB, bool>) {
    return al_fx_wrap(static_cast<uint64_t>(static_cast<int64_t>(a))) >> (static_cast<uint64_t>(static_cast<int64_t>(b)) & 63ULL);
  } else { (void)a; (void)b; return AlVal{}; }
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
template <typename C> inline auto al_reverse(const C& xs) {
  using D = std::decay_t<C>;
  if constexpr (requires { xs.rbegin(); xs.rend(); } && !std::is_same_v<D, std::string>) return D(xs.rbegin(), xs.rend());
  else return AlVal(xs);
}

/// Serialize a list of unsigned 32-bit integers into little-endian bytes for static .rodata.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_sha1_u32_bytes(auto ws, auto acc) {
  if (al_is_null(ws)) {
    return al_reverse(acc);
  } else {
    const auto w = al_head(ws);
    return xa_air_rt_w1d_sha1_u32_bytes(
      al_tail(ws),
      al_cons((al_shr(w, int64_t{24}) & int64_t{255}), al_cons((al_shr(w, int64_t{16}) & int64_t{255}), al_cons((al_shr(w, int64_t{8}) & int64_t{255}), al_cons((w & int64_t{255}), acc))))
    );
  }
}

/// Static FIPS 180-4 Section 5.3.1 SHA-1 initial hash values H0..H4 in native little-endian u32 order.
[[nodiscard]] AlVal xa_air_rt_w1d_sha1_data() {
  return al_list(
    al_list(
      al_sym("data"),
      "rt_d_sha1_iv",
      "raw",
      xa_air_rt_w1d_sha1_u32_bytes(
        sexp(
          int64_t{1732584193},
          int64_t{4023233417LL},
          int64_t{2562383102LL},
          int64_t{271733878},
          int64_t{3285377520LL}
        ),
        nullptr
      )
    )
  );
}

/// Emit the core state-update pair for one SHA-1 round `rnd` using current schedule word `w`.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_sha1_step(auto rnd, auto va, auto vb, auto vc, auto vd, auto ve) {
  const auto fexpr = [&]() -> AlVal {
    if (rnd < int64_t{20}) {
      return al_list(al_sym("xor"), vd, al_list(al_sym("and"), vb, al_list(al_sym("xor"), vc, vd)));
    } else if (rnd < int64_t{40}) {
      return al_list(al_sym("xor"), vb, al_list(al_sym("xor"), vc, vd));
    } else if (rnd < int64_t{60}) {
      return al_list(
        al_sym("or"),
        al_list(al_sym("and"), vb, vc),
        al_list(al_sym("and"), vd, al_list(al_sym("or"), vb, vc))
      );
    } else {
      return al_list(al_sym("xor"), vb, al_list(al_sym("xor"), vc, vd));
    }
  }();
  const auto kconst = [&]() -> AlVal {
    if (rnd < int64_t{20}) {
      return int64_t{1518500249};
    } else if (rnd < int64_t{40}) {
      return int64_t{1859775393};
    } else if (rnd < int64_t{60}) {
      return int64_t{-1894007588};
    } else {
      return int64_t{-899497514};
    }
  }();
  return al_list(
    al_list(
      al_sym("set!"),
      ve,
      al_list(
        al_sym("+"),
        al_list(
          al_sym("+"),
          al_list(al_sym("+"), ve, al_list(al_sym("rotr32"), va, int64_t{27})),
          al_list(al_sym("+"), fexpr, kconst)
        ),
        al_sym("w")
      )
    ),
    al_list(al_sym("set!"), vb, al_list(al_sym("rotr32"), vb, int64_t{2}))
  );
}

/// Emit cyclic 16-word message-schedule expansion and state update for SHA-1 round `rnd` in 16..79.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_sha1_sched_step(auto rnd, auto va, auto vb, auto vc, auto vd, auto ve) {
  const auto s = (rnd & int64_t{15});
  const auto i2 = ((s + int64_t{2}) & int64_t{15});
  const auto i8 = ((s + int64_t{8}) & int64_t{15});
  const auto i13 = ((s + int64_t{13}) & int64_t{15});
  const auto wload = al_list(
    al_sym("set!"),
    al_sym("w"),
    al_list(
      al_sym("rotr32"),
      al_list(
        al_sym("xor"),
        al_list(
          al_sym("xor"),
          al_list(
            al_sym("zext"),
            al_sym("i64"),
            al_list(al_sym("load"), al_sym("i32"), al_sym("wp"), (i13 * int64_t{4}))
          ),
          al_list(
            al_sym("zext"),
            al_sym("i64"),
            al_list(al_sym("load"), al_sym("i32"), al_sym("wp"), (i8 * int64_t{4}))
          )
        ),
        al_list(
          al_sym("xor"),
          al_list(
            al_sym("zext"),
            al_sym("i64"),
            al_list(al_sym("load"), al_sym("i32"), al_sym("wp"), (i2 * int64_t{4}))
          ),
          al_list(
            al_sym("zext"),
            al_sym("i64"),
            al_list(al_sym("load"), al_sym("i32"), al_sym("wp"), (s * int64_t{4}))
          )
        )
      ),
      int64_t{31}
    )
  );
  const auto step = xa_air_rt_w1d_sha1_step(rnd, va, vb, vc, vd, ve);
  if (rnd < int64_t{77}) {
    return al_cons(wload, al_cons(al_list(
      al_sym("store"),
      al_sym("i32"),
      al_sym("wp"),
      (s * int64_t{4}),
      sexp(al_sym("trunc"), al_sym("i32"), al_sym("w"))
    ), step));
  } else {
    return al_cons(wload, step);
  }
}

/// Flatten all 80 unrolled SHA-1 rounds while rotating the five working variable names each step.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_sha1_rounds(auto rnd, auto stvars, auto acc) {
  if (rnd >= int64_t{80}) {
    return acc;
  } else {
    const auto va = al_nth(int64_t{0}, stvars);
    const auto vb = al_nth(int64_t{1}, stvars);
    const auto vc = al_nth(int64_t{2}, stvars);
    const auto vd = al_nth(int64_t{3}, stvars);
    const auto ve = al_nth(int64_t{4}, stvars);
    const auto nst = al_list(ve, va, vb, vc, vd);
    const auto stmts = [&]() -> AlVal {
      if (rnd < int64_t{16}) {
        const auto step = xa_air_rt_w1d_sha1_step(rnd, va, vb, vc, vd, ve);
        if ((rnd & int64_t{1}) == int64_t{0}) {
          return al_cons(al_list(
            al_sym("set!"),
            al_sym("qw"),
            al_list(
              al_sym("bswap64"),
              al_list(al_sym("load"), al_sym("i64"), al_sym("bp"), (rnd * int64_t{4}))
            )
          ), al_cons(sexp(al_sym("set!"), al_sym("w"), sexp(al_sym("shr"), al_sym("qw"), int64_t{32})), al_cons(al_list(
            al_sym("store"),
            al_sym("i32"),
            al_sym("wp"),
            (rnd * int64_t{4}),
            sexp(al_sym("trunc"), al_sym("i32"), al_sym("w"))
          ), step)));
        } else {
          return al_cons(sexp(al_sym("set!"), al_sym("w"), al_sym("qw")), al_cons(al_list(
            al_sym("store"),
            al_sym("i32"),
            al_sym("wp"),
            (rnd * int64_t{4}),
            sexp(al_sym("trunc"), al_sym("i32"), al_sym("w"))
          ), step));
        }
      } else {
        return xa_air_rt_w1d_sha1_sched_step(rnd, va, vb, vc, vd, ve);
      }
    }();
    return xa_air_rt_w1d_sha1_rounds((rnd + int64_t{1}), nst, xa_append_fast(acc, stmts));
  }
}

/// Fully unrolled constant-time 80-round FIPS 180-4 SHA-1 multi-block compressor `rt_w1d_sha1_compress`.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_sha1_compress_routine() {
  const auto rounds = xa_air_rt_w1d_sha1_rounds(
    int64_t{0},
    sexp(al_sym("a"), al_sym("b"), al_sym("c"), al_sym("d"), al_sym("e")),
    nullptr
  );
  return al_list(
    al_sym("routine"),
    "rt_w1d_sha1_compress",
    sexp(
      sexp(al_sym("st"), al_sym("ptr")),
      sexp(al_sym("blk"), al_sym("i64")),
      sexp(al_sym("nblks"), al_sym("i64")),
      sexp(al_sym("wp"), al_sym("ptr"))
    ),
    al_sym("->"),
    nullptr,
    sexp(al_sym("attrs"), al_sym("noguard")),
    al_list(
      al_sym("let"),
      sexp(
        sexp(al_sym("bp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("blk"))),
        sexp(al_sym("rem"), al_sym("i64"), al_sym("nblks")),
        sexp(al_sym("qw"), al_sym("i64"), int64_t{0}),
        sexp(al_sym("w"), al_sym("i64"), int64_t{0})
      ),
      al_list(
        al_sym("while"),
        sexp(al_sym(">"), al_sym("rem"), int64_t{0}),
        al_list(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("a"),
              al_sym("i64"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{0})
              )
            ),
            sexp(
              al_sym("b"),
              al_sym("i64"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{4})
              )
            ),
            sexp(
              al_sym("c"),
              al_sym("i64"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{8})
              )
            ),
            sexp(
              al_sym("d"),
              al_sym("i64"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{12})
              )
            ),
            sexp(
              al_sym("e"),
              al_sym("i64"),
              sexp(
                al_sym("zext"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{16})
              )
            )
          ),
          al_cons(al_sym("progn"), rounds),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("st"),
            int64_t{0},
            sexp(
              al_sym("trunc"),
              al_sym("i32"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{0})
                ),
                al_sym("a")
              )
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("st"),
            int64_t{4},
            sexp(
              al_sym("trunc"),
              al_sym("i32"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{4})
                ),
                al_sym("b")
              )
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("st"),
            int64_t{8},
            sexp(
              al_sym("trunc"),
              al_sym("i32"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{8})
                ),
                al_sym("c")
              )
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("st"),
            int64_t{12},
            sexp(
              al_sym("trunc"),
              al_sym("i32"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{12})
                ),
                al_sym("d")
              )
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("st"),
            int64_t{16},
            sexp(
              al_sym("trunc"),
              al_sym("i32"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{16})
                ),
                al_sym("e")
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("bp"), sexp(al_sym("ptr+"), al_sym("bp"), int64_t{64})),
          sexp(al_sym("set!"), al_sym("rem"), sexp(al_sym("-"), al_sym("rem"), int64_t{1}))
        )
      )
    )
  );
}

/// SHA-1 block-zero helper, HW leaf stub, raw driver and `bytes-sha1` builtin entrypoint.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_sha1_hash_routines() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_sha1_blocks_shani",
      sexp(
        sexp(al_sym("st"), al_sym("ptr")),
        sexp(al_sym("blk"), al_sym("i64")),
        sexp(al_sym("nblks"), al_sym("i64"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("noinline"), al_sym("hw-sha1")),
      sexp(al_sym("ret"))
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_sha1_zero64",
      sexp(sexp(al_sym("p"), al_sym("ptr"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{0}, int64_t{0}),
      sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{8}, int64_t{0}),
      sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{16}, int64_t{0}),
      sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{24}, int64_t{0}),
      sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{32}, int64_t{0}),
      sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{40}, int64_t{0}),
      sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{48}, int64_t{0}),
      sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{56}, int64_t{0})
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_sha1_raw",
      sexp(
        sexp(al_sym("mp"), al_sym("i64")),
        sexp(al_sym("mlen"), al_sym("i64")),
        sexp(al_sym("op"), al_sym("i64"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("iv"),
            al_sym("ptr"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_sha1_iv")))
          ),
          sexp(
            al_sym("shani"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_sha_ni")),
              int64_t{0}
            )
          ),
          sexp(al_sym("scr"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{224})),
          sexp(al_sym("st"), al_sym("ptr"), al_sym("scr")),
          sexp(al_sym("wp"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("scr"), int64_t{24})),
          sexp(al_sym("blk"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("scr"), int64_t{88})),
          sexp(al_sym("nfull"), al_sym("i64"), sexp(al_sym("shr"), al_sym("mlen"), int64_t{6})),
          sexp(al_sym("rem"), al_sym("i64"), sexp(al_sym("and"), al_sym("mlen"), int64_t{63}))
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("st"),
          int64_t{0},
          sexp(al_sym("load"), al_sym("i64"), al_sym("iv"), int64_t{0})
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("st"),
          int64_t{8},
          sexp(al_sym("load"), al_sym("i64"), al_sym("iv"), int64_t{8})
        ),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          al_sym("st"),
          int64_t{16},
          sexp(al_sym("load"), al_sym("i32"), al_sym("iv"), int64_t{16})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("nfull"), int64_t{0}),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("shani"), int64_t{1}),
            sexp(
              al_sym("call-void"),
              "rt_sha1_blocks_shani",
              al_sym("st"),
              al_sym("mp"),
              al_sym("nfull")
            ),
            sexp(
              al_sym("call-void"),
              "rt_w1d_sha1_compress",
              al_sym("st"),
              al_sym("mp"),
              al_sym("nfull"),
              al_sym("wp")
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_w1d_sha1_zero64", al_sym("blk")),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), al_sym("rem"), int64_t{56}),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sha1_zero64",
            sexp(al_sym("ptr+"), al_sym("blk"), int64_t{64})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("rem"), int64_t{0}),
          sexp(
            al_sym("memcpy"),
            al_sym("blk"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("+"), al_sym("mp"), sexp(al_sym("shl"), al_sym("nfull"), int64_t{6}))
            ),
            al_sym("rem")
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i8"),
          al_sym("blk"),
          al_sym("rem"),
          sexp(al_sym("trunc"), al_sym("i8"), int64_t{128})
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("nb"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(al_sym(">="), al_sym("rem"), int64_t{56}),
                int64_t{2},
                int64_t{1}
              )
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("blk"),
            sexp(al_sym("-"), sexp(al_sym("shl"), al_sym("nb"), int64_t{6}), int64_t{8}),
            sexp(al_sym("bswap64"), sexp(al_sym("shl"), al_sym("mlen"), int64_t{3}))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("shani"), int64_t{1}),
            sexp(
              al_sym("call-void"),
              "rt_sha1_blocks_shani",
              al_sym("st"),
              sexp(al_sym("ptr->i64"), al_sym("blk")),
              al_sym("nb")
            ),
            sexp(
              al_sym("call-void"),
              "rt_w1d_sha1_compress",
              al_sym("st"),
              sexp(al_sym("ptr->i64"), al_sym("blk")),
              al_sym("nb"),
              al_sym("wp")
            )
          )
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("o"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("op")))),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("o"),
            int64_t{0},
            sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{0}))
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("o"),
            int64_t{4},
            sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{4}))
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("o"),
            int64_t{8},
            sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{8}))
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("o"),
            int64_t{12},
            sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{12}))
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("o"),
            int64_t{16},
            sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{16}))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("shani"), int64_t{1}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("store"), al_sym("i64"), al_sym("st"), int64_t{0}, int64_t{0}),
            sexp(al_sym("store"), al_sym("i64"), al_sym("st"), int64_t{8}, int64_t{0}),
            sexp(al_sym("store"), al_sym("i64"), al_sym("st"), int64_t{16}, int64_t{0}),
            sexp(al_sym("call-void"), "rt_w1d_sha1_zero64", al_sym("blk")),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("rem"), int64_t{56}),
              sexp(
                al_sym("call-void"),
                "rt_w1d_sha1_zero64",
                sexp(al_sym("ptr+"), al_sym("blk"), int64_t{64})
              )
            )
          ),
          sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("scr"), int64_t{224})
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_bytes_sha1",
      sexp(sexp(al_sym("data"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wd"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("data")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wd"), int64_t{7}), int64_t{2}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_str"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sb_charge",
            sexp(
              al_sym("+"),
              int64_t{1},
              sexp(
                al_sym("shr"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wd"), int64_t{2})),
                  int64_t{8}
                ),
                int64_t{6}
              )
            )
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("out"), al_sym("val"), sexp(al_sym("call"), "rt_str_alloc", int64_t{20})),
            sexp(
              al_sym("od"),
              al_sym("i64"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("data")), int64_t{2})
            ),
            sexp(
              al_sym("oo"),
              al_sym("i64"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2})
            )
          ),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sha1_raw",
            sexp(al_sym("+"), al_sym("od"), int64_t{16}),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("od")), int64_t{8}),
            sexp(al_sym("+"), al_sym("oo"), int64_t{16})
          ),
          sexp(al_sym("ret"), al_sym("out"))
        )
      )
    )
  );
}

/// RFC 2104 HMAC-SHA1 raw driver and `bytes-hmac-sha1` builtin entrypoint.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_hmac_sha1_routines() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w1d_hmac_sha1_raw",
      sexp(
        sexp(al_sym("kp"), al_sym("i64")),
        sexp(al_sym("klen"), al_sym("i64")),
        sexp(al_sym("mp"), al_sym("i64")),
        sexp(al_sym("mlen"), al_sym("i64")),
        sexp(al_sym("op"), al_sym("i64"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("iv"),
            al_sym("ptr"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_sha1_iv")))
          ),
          sexp(
            al_sym("hcp"),
            al_sym("ptr"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_hmac_consts"))
            )
          ),
          sexp(
            al_sym("shani"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_has_sha_ni")),
              int64_t{0}
            )
          ),
          sexp(
            al_sym("ip_c"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("hcp"), int64_t{0})
          ),
          sexp(
            al_sym("op_c"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("hcp"), int64_t{16})
          ),
          sexp(al_sym("scr"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{408})),
          sexp(al_sym("st"), al_sym("ptr"), al_sym("scr")),
          sexp(al_sym("wp"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("scr"), int64_t{24})),
          sexp(al_sym("ipad"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("scr"), int64_t{88})),
          sexp(al_sym("blk"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("scr"), int64_t{152})),
          sexp(al_sym("opad"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("scr"), int64_t{280})),
          sexp(al_sym("oblk"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("scr"), int64_t{344})),
          sexp(al_sym("nfull"), al_sym("i64"), sexp(al_sym("shr"), al_sym("mlen"), int64_t{6})),
          sexp(al_sym("rem"), al_sym("i64"), sexp(al_sym("and"), al_sym("mlen"), int64_t{63})),
          sexp(al_sym("j"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("call-void"), "rt_w1d_sha1_zero64", al_sym("ipad")),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("klen"), int64_t{64}),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sha1_raw",
            al_sym("kp"),
            al_sym("klen"),
            sexp(al_sym("ptr->i64"), al_sym("ipad"))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym(">"), al_sym("klen"), int64_t{0}),
            sexp(
              al_sym("memcpy"),
              al_sym("ipad"),
              sexp(al_sym("i64->ptr"), al_sym("kp")),
              al_sym("klen")
            )
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("j"), int64_t{64}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("kw"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("ipad"), al_sym("j"))
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("opad"),
              al_sym("j"),
              sexp(al_sym("xor"), al_sym("kw"), al_sym("op_c"))
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              al_sym("ipad"),
              al_sym("j"),
              sexp(al_sym("xor"), al_sym("kw"), al_sym("ip_c"))
            )
          ),
          sexp(al_sym("set!"), al_sym("j"), sexp(al_sym("+"), al_sym("j"), int64_t{8}))
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("st"),
          int64_t{0},
          sexp(al_sym("load"), al_sym("i64"), al_sym("iv"), int64_t{0})
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("st"),
          int64_t{8},
          sexp(al_sym("load"), al_sym("i64"), al_sym("iv"), int64_t{8})
        ),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          al_sym("st"),
          int64_t{16},
          sexp(al_sym("load"), al_sym("i32"), al_sym("iv"), int64_t{16})
        ),
        sexp(al_sym("call-void"), "rt_w1d_sha1_zero64", al_sym("blk")),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), al_sym("rem"), int64_t{56}),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sha1_zero64",
            sexp(al_sym("ptr+"), al_sym("blk"), int64_t{64})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("rem"), int64_t{0}),
          sexp(
            al_sym("memcpy"),
            al_sym("blk"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("+"), al_sym("mp"), sexp(al_sym("shl"), al_sym("nfull"), int64_t{6}))
            ),
            al_sym("rem")
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i8"),
          al_sym("blk"),
          al_sym("rem"),
          sexp(al_sym("trunc"), al_sym("i8"), int64_t{128})
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("nb"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(al_sym(">="), al_sym("rem"), int64_t{56}),
                int64_t{2},
                int64_t{1}
              )
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            al_sym("blk"),
            sexp(al_sym("-"), sexp(al_sym("shl"), al_sym("nb"), int64_t{6}), int64_t{8}),
            sexp(
              al_sym("bswap64"),
              sexp(al_sym("shl"), sexp(al_sym("+"), al_sym("mlen"), int64_t{64}), int64_t{3})
            )
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("shani"), int64_t{1}),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("nfull"), int64_t{0}),
              sexp(
                al_sym("call-void"),
                "rt_sha1_blocks_shani",
                al_sym("st"),
                sexp(al_sym("ptr->i64"), al_sym("ipad")),
                sexp(al_sym("+"), al_sym("nb"), int64_t{1})
              ),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("call-void"),
                  "rt_sha1_blocks_shani",
                  al_sym("st"),
                  sexp(al_sym("ptr->i64"), al_sym("ipad")),
                  int64_t{1}
                ),
                sexp(
                  al_sym("call-void"),
                  "rt_sha1_blocks_shani",
                  al_sym("st"),
                  al_sym("mp"),
                  al_sym("nfull")
                ),
                sexp(
                  al_sym("call-void"),
                  "rt_sha1_blocks_shani",
                  al_sym("st"),
                  sexp(al_sym("ptr->i64"), al_sym("blk")),
                  al_sym("nb")
                )
              )
            ),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("call-void"),
                "rt_w1d_sha1_compress",
                al_sym("st"),
                sexp(al_sym("ptr->i64"), al_sym("ipad")),
                int64_t{1},
                al_sym("wp")
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym(">"), al_sym("nfull"), int64_t{0}),
                sexp(
                  al_sym("call-void"),
                  "rt_w1d_sha1_compress",
                  al_sym("st"),
                  al_sym("mp"),
                  al_sym("nfull"),
                  al_sym("wp")
                )
              ),
              sexp(
                al_sym("call-void"),
                "rt_w1d_sha1_compress",
                al_sym("st"),
                sexp(al_sym("ptr->i64"), al_sym("blk")),
                al_sym("nb"),
                al_sym("wp")
              )
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_w1d_sha1_zero64", al_sym("oblk")),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          al_sym("oblk"),
          int64_t{0},
          sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{0}))
        ),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          al_sym("oblk"),
          int64_t{4},
          sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{4}))
        ),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          al_sym("oblk"),
          int64_t{8},
          sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{8}))
        ),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          al_sym("oblk"),
          int64_t{12},
          sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{12}))
        ),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          al_sym("oblk"),
          int64_t{16},
          sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{16}))
        ),
        sexp(
          al_sym("store"),
          al_sym("i8"),
          al_sym("oblk"),
          int64_t{20},
          sexp(al_sym("trunc"), al_sym("i8"), int64_t{128})
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("oblk"),
          int64_t{56},
          sexp(al_sym("bswap64"), int64_t{672})
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("st"),
          int64_t{0},
          sexp(al_sym("load"), al_sym("i64"), al_sym("iv"), int64_t{0})
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          al_sym("st"),
          int64_t{8},
          sexp(al_sym("load"), al_sym("i64"), al_sym("iv"), int64_t{8})
        ),
        sexp(
          al_sym("store"),
          al_sym("i32"),
          al_sym("st"),
          int64_t{16},
          sexp(al_sym("load"), al_sym("i32"), al_sym("iv"), int64_t{16})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("shani"), int64_t{1}),
          sexp(
            al_sym("call-void"),
            "rt_sha1_blocks_shani",
            al_sym("st"),
            sexp(al_sym("ptr->i64"), al_sym("opad")),
            int64_t{2}
          ),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sha1_compress",
            al_sym("st"),
            sexp(al_sym("ptr->i64"), al_sym("opad")),
            int64_t{2},
            al_sym("wp")
          )
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("o"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("op")))),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("o"),
            int64_t{0},
            sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{0}))
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("o"),
            int64_t{4},
            sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{4}))
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("o"),
            int64_t{8},
            sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{8}))
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("o"),
            int64_t{12},
            sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{12}))
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("o"),
            int64_t{16},
            sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{16}))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("shani"), int64_t{1}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("store"), al_sym("i64"), al_sym("st"), int64_t{0}, int64_t{0}),
            sexp(al_sym("store"), al_sym("i64"), al_sym("st"), int64_t{8}, int64_t{0}),
            sexp(al_sym("store"), al_sym("i64"), al_sym("st"), int64_t{16}, int64_t{0}),
            sexp(al_sym("call-void"), "rt_w1d_sha1_zero64", al_sym("ipad")),
            sexp(al_sym("call-void"), "rt_w1d_sha1_zero64", al_sym("blk")),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("rem"), int64_t{56}),
              sexp(
                al_sym("call-void"),
                "rt_w1d_sha1_zero64",
                sexp(al_sym("ptr+"), al_sym("blk"), int64_t{64})
              )
            ),
            sexp(al_sym("call-void"), "rt_w1d_sha1_zero64", al_sym("opad")),
            sexp(al_sym("call-void"), "rt_w1d_sha1_zero64", al_sym("oblk"))
          ),
          sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("scr"), int64_t{408})
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_bytes_hmac_sha1",
      sexp(sexp(al_sym("key"), al_sym("val")), sexp(al_sym("msg"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("wk"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("key"))),
          sexp(al_sym("wm"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("msg")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wk"), int64_t{7}), int64_t{2}),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wm"), int64_t{7}), int64_t{2})
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_err_not_str"),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("klen0"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wk"), int64_t{2})),
                  int64_t{8}
                )
              ),
              sexp(
                al_sym("mlen0"),
                al_sym("i64"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wm"), int64_t{2})),
                  int64_t{8}
                )
              ),
              sexp(
                al_sym("kcost"),
                al_sym("i64"),
                sexp(
                  al_sym("select"),
                  sexp(al_sym(">"), al_sym("klen0"), int64_t{64}),
                  al_sym("klen0"),
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("call-void"),
              "rt_w1d_sb_charge",
              sexp(
                al_sym("+"),
                int64_t{2},
                sexp(al_sym("shr"), sexp(al_sym("+"), al_sym("kcost"), al_sym("mlen0")), int64_t{6})
              )
            )
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("out"), al_sym("val"), sexp(al_sym("call"), "rt_str_alloc", int64_t{20})),
            sexp(
              al_sym("ok"),
              al_sym("i64"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("key")), int64_t{2})
            ),
            sexp(
              al_sym("om"),
              al_sym("i64"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("msg")), int64_t{2})
            ),
            sexp(
              al_sym("oo"),
              al_sym("i64"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2})
            )
          ),
          sexp(
            al_sym("call-void"),
            "rt_w1d_hmac_sha1_raw",
            sexp(al_sym("+"), al_sym("ok"), int64_t{16}),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("ok")), int64_t{8}),
            sexp(al_sym("+"), al_sym("om"), int64_t{16}),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("om")), int64_t{8}),
            sexp(al_sym("+"), al_sym("oo"), int64_t{16})
          ),
          sexp(al_sym("ret"), al_sym("out"))
        )
      )
    )
  );
}

/// Complete SHA-1 and HMAC-SHA1 routine list merged into `xa-air-rt-w1d-routines`.
[[nodiscard]] AlVal xa_air_rt_w1d_sha1_routines() {
  return al_cons(xa_air_rt_w1d_sha1_compress_routine(), xa_append_fast(xa_air_rt_w1d_sha1_hash_routines(), xa_air_rt_w1d_hmac_sha1_routines()));
}


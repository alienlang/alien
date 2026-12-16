// [Alien pure view (cpp) | 17 fns, 0 structs | 0 effectful]

#include <any>
#include <cstddef>
#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <stdexcept>
#include <string>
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

/// Compact constant-time 80-round FIPS 180-4 SHA-1 multi-block SW fallback compressor `rt_w1d_sha1_compress`.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_sha1_compress_routine() {
  return sexp(al_sym("routine"), "rt_w1d_sha1_compress", sexp(
    sexp(al_sym("st"), al_sym("ptr")),
    sexp(al_sym("$x7"), al_sym("blk"), al_sym("nblks")),
    sexp(al_sym("wp"), al_sym("ptr"))
  ), al_sym("->"), nullptr, sexp(al_sym("attrs"), al_sym("noguard")), sexp(
    al_sym("let"),
    sexp(
      sexp(al_sym("bp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("blk"))),
      sexp(al_sym("rem"), al_sym("i64"), al_sym("nblks"))
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym(">"), al_sym("rem"), int64_t{0}),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("a"),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{0})
          ),
          al_sym("b"),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{4})
          ),
          al_sym("c"),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{8})
          ),
          al_sym("d"),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{12})
          ),
          al_sym("e"),
          sexp(
            al_sym("zext"),
            al_sym("i64"),
            sexp(al_sym("load"), al_sym("i32"), al_sym("st"), int64_t{16})
          ),
          al_sym("rnd"),
          int64_t{0}
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("rnd"), int64_t{80}),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("s"),
              sexp(al_sym("and"), al_sym("rnd"), int64_t{15}),
              al_sym("s4"),
              sexp(al_sym("shl"), al_sym("s"), int64_t{2}),
              al_sym("w"),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("rnd"), int64_t{16}),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("bp"), al_sym("s4")))
                ),
                sexp(
                  al_sym("rotr32"),
                  sexp(
                    al_sym("xor"),
                    sexp(
                      al_sym("xor"),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(
                          al_sym("load"),
                          al_sym("i32"),
                          al_sym("wp"),
                          sexp(
                            al_sym("shl"),
                            sexp(al_sym("and"), sexp(al_sym("+"), al_sym("s"), int64_t{13}), int64_t{15}),
                            int64_t{2}
                          )
                        )
                      ),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(
                          al_sym("load"),
                          al_sym("i32"),
                          al_sym("wp"),
                          sexp(
                            al_sym("shl"),
                            sexp(al_sym("and"), sexp(al_sym("+"), al_sym("s"), int64_t{8}), int64_t{15}),
                            int64_t{2}
                          )
                        )
                      )
                    ),
                    sexp(
                      al_sym("xor"),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(
                          al_sym("load"),
                          al_sym("i32"),
                          al_sym("wp"),
                          sexp(
                            al_sym("shl"),
                            sexp(al_sym("and"), sexp(al_sym("+"), al_sym("s"), int64_t{2}), int64_t{15}),
                            int64_t{2}
                          )
                        )
                      ),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(al_sym("load"), al_sym("i32"), al_sym("wp"), al_sym("s4"))
                      )
                    )
                  ),
                  int64_t{31}
                )
              ),
              al_sym("f"),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("rnd"), int64_t{20}),
                sexp(
                  al_sym("xor"),
                  al_sym("d"),
                  sexp(al_sym("and"), al_sym("b"), sexp(al_sym("xor"), al_sym("c"), al_sym("d")))
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("<"), al_sym("rnd"), int64_t{40}),
                  sexp(al_sym("xor"), al_sym("b"), sexp(al_sym("xor"), al_sym("c"), al_sym("d"))),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("<"), al_sym("rnd"), int64_t{60}),
                    sexp(
                      al_sym("or"),
                      sexp(al_sym("and"), al_sym("b"), al_sym("c")),
                      sexp(al_sym("and"), al_sym("d"), sexp(al_sym("or"), al_sym("b"), al_sym("c")))
                    ),
                    sexp(al_sym("xor"), al_sym("b"), sexp(al_sym("xor"), al_sym("c"), al_sym("d")))
                  )
                )
              ),
              al_sym("k"),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("rnd"), int64_t{20}),
                int64_t{1518500249},
                sexp(
                  al_sym("if"),
                  sexp(al_sym("<"), al_sym("rnd"), int64_t{40}),
                  int64_t{1859775393},
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("<"), al_sym("rnd"), int64_t{60}),
                    int64_t{-1894007588},
                    int64_t{-899497514}
                  )
                )
              ),
              al_sym("t0"),
              sexp(
                al_sym("+"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("+"), al_sym("e"), sexp(al_sym("rotr32"), al_sym("a"), int64_t{27})),
                  sexp(al_sym("+"), al_sym("f"), al_sym("k"))
                ),
                al_sym("w")
              )
            ),
            sexp(
              al_sym("store"),
              al_sym("i32"),
              al_sym("wp"),
              al_sym("s4"),
              sexp(al_sym("trunc"), al_sym("i32"), al_sym("w"))
            ),
            sexp(
              al_sym("$x10"),
              al_sym("e"),
              al_sym("d"),
              al_sym("d"),
              al_sym("c"),
              al_sym("c"),
              sexp(al_sym("rotr32"), al_sym("b"), int64_t{2}),
              al_sym("b"),
              al_sym("a"),
              al_sym("a"),
              al_sym("t0")
            ),
            sexp(al_sym("$x23"), al_sym("rnd"), int64_t{1})
          )
        ),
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
        sexp(al_sym("$x24"), al_sym("rem"), int64_t{1})
      )
    )
  ));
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
        sexp(al_sym("$x7"), al_sym("blk"), al_sym("nblks"))
      ),
      al_sym("->"),
      nullptr,
      sexp(
        al_sym("attrs"),
        al_sym("noguard"),
        al_sym("no-tc"),
        al_sym("noinline"),
        al_sym("hw-sha1")
      ),
      sexp(al_sym("ret"))
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_sha1_zero64",
      sexp(sexp(al_sym("p"), al_sym("ptr"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("$x3"),
        al_sym("p"),
        int64_t{0},
        int64_t{0},
        int64_t{8},
        int64_t{0},
        int64_t{16},
        int64_t{0},
        int64_t{24},
        int64_t{0},
        int64_t{32},
        int64_t{0},
        int64_t{40},
        int64_t{0},
        int64_t{48},
        int64_t{0},
        int64_t{56},
        int64_t{0}
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_sha1_raw",
      sexp(sexp(al_sym("$x7"), al_sym("mp"), al_sym("mlen"), al_sym("op"))),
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
          sexp(al_sym("shani"), al_sym("i64"), sexp(al_sym("call"), "rt_w1d_sha256_hw_flag")),
          sexp(al_sym("scr"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{224})),
          sexp(al_sym("st"), al_sym("ptr"), al_sym("scr")),
          sexp(al_sym("wp"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("scr"), int64_t{24})),
          sexp(al_sym("blk"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("scr"), int64_t{88})),
          sexp(
            al_sym("$x2"),
            al_sym("nfull"),
            sexp(al_sym("shr"), al_sym("mlen"), int64_t{6}),
            al_sym("rem"),
            sexp(al_sym("and"), al_sym("mlen"), int64_t{63})
          )
        ),
        sexp(
          al_sym("$x3"),
          al_sym("st"),
          int64_t{0},
          sexp(al_sym("load"), al_sym("i64"), al_sym("iv"), int64_t{0}),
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
        sexp(al_sym("$x4"), al_sym("blk"), al_sym("rem"), int64_t{128}),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("nb"),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("rem"), int64_t{56}),
              int64_t{2},
              int64_t{1}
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
            sexp(
              al_sym("$x3"),
              al_sym("st"),
              int64_t{0},
              int64_t{0},
              int64_t{8},
              int64_t{0},
              int64_t{16},
              int64_t{0}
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
        al_sym("$x9"),
        sexp(al_sym("wd"), sexp(al_sym("val->i64"), al_sym("data"))),
        sexp(
          al_sym("$x11"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wd"), int64_t{7}), int64_t{2}),
          sexp(al_sym("call-void"), "rt_err_not_str"),
          sexp(al_sym("ret"), sexp(nullptr))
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
                sexp(al_sym("$x6"), sexp(al_sym("-"), al_sym("wd"), int64_t{2}), int64_t{8}),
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
              al_sym("$x2"),
              al_sym("od"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("data")), int64_t{2}),
              al_sym("oo"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2})
            )
          ),
          sexp(
            al_sym("call-void"),
            "rt_w1d_sha1_raw",
            sexp(al_sym("+"), al_sym("od"), int64_t{16}),
            sexp(al_sym("$x6"), al_sym("od"), int64_t{8}),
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
  return sexp(sexp(al_sym("routine"), "rt_w1d_hmac_sha1_raw", sexp(
    sexp(
      al_sym("$x7"),
      al_sym("kp"),
      al_sym("klen"),
      al_sym("mp"),
      al_sym("mlen"),
      al_sym("op")
    )
  ), al_sym("->"), nullptr, sexp(al_sym("attrs"), al_sym("noguard")), sexp(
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
        al_sym("$x2"),
        al_sym("shani"),
        sexp(al_sym("call"), "rt_w1d_sha256_hw_flag"),
        al_sym("ip_c"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("hcp"), int64_t{0}),
        al_sym("op_c"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("hcp"), int64_t{16})
      ),
      sexp(al_sym("scr"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{408})),
      sexp(al_sym("st"), al_sym("ptr"), al_sym("scr")),
      sexp(al_sym("wp"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("scr"), int64_t{24})),
      sexp(al_sym("ipad"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("scr"), int64_t{88})),
      sexp(al_sym("blk"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("scr"), int64_t{152})),
      sexp(al_sym("opad"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("scr"), int64_t{280})),
      sexp(al_sym("oblk"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("scr"), int64_t{344})),
      sexp(
        al_sym("$x2"),
        al_sym("nfull"),
        sexp(al_sym("shr"), al_sym("mlen"), int64_t{6}),
        al_sym("rem"),
        sexp(al_sym("and"), al_sym("mlen"), int64_t{63}),
        al_sym("j"),
        int64_t{0}
      )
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
        al_sym("$x9"),
        sexp(al_sym("kw"), sexp(al_sym("load"), al_sym("i64"), al_sym("ipad"), al_sym("j"))),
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
      sexp(al_sym("$x23"), al_sym("j"), int64_t{8})
    ),
    sexp(
      al_sym("$x3"),
      al_sym("st"),
      int64_t{0},
      sexp(al_sym("load"), al_sym("i64"), al_sym("iv"), int64_t{0}),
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
    sexp(al_sym("$x4"), al_sym("blk"), al_sym("rem"), int64_t{128}),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("nb"),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), al_sym("rem"), int64_t{56}),
          int64_t{2},
          int64_t{1}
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
          al_sym("$x13"),
          al_sym("nfull"),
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
    sexp(al_sym("$x4"), al_sym("oblk"), int64_t{20}, int64_t{128}),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      al_sym("oblk"),
      int64_t{56},
      sexp(al_sym("bswap64"), int64_t{672})
    ),
    sexp(
      al_sym("$x3"),
      al_sym("st"),
      int64_t{0},
      sexp(al_sym("load"), al_sym("i64"), al_sym("iv"), int64_t{0}),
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
        sexp(
          al_sym("$x3"),
          al_sym("st"),
          int64_t{0},
          int64_t{0},
          int64_t{8},
          int64_t{0},
          int64_t{16},
          int64_t{0}
        ),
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
  )), sexp(
    al_sym("routine"),
    "rt_b_bytes_hmac_sha1",
    sexp(sexp(al_sym("key"), al_sym("val")), sexp(al_sym("msg"), al_sym("val"))),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("wk"),
        sexp(al_sym("val->i64"), al_sym("key")),
        al_sym("wm"),
        sexp(al_sym("val->i64"), al_sym("msg"))
      ),
      sexp(
        al_sym("$x11"),
        sexp(
          al_sym("or"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wk"), int64_t{7}), int64_t{2}),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wm"), int64_t{7}), int64_t{2})
        ),
        sexp(al_sym("call-void"), "rt_err_not_str"),
        sexp(al_sym("ret"), sexp(nullptr))
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("klen0"),
            sexp(al_sym("$x6"), sexp(al_sym("-"), al_sym("wk"), int64_t{2}), int64_t{8}),
            al_sym("mlen0"),
            sexp(al_sym("$x6"), sexp(al_sym("-"), al_sym("wm"), int64_t{2}), int64_t{8}),
            al_sym("kcost"),
            sexp(
              al_sym("select"),
              sexp(al_sym(">"), al_sym("klen0"), int64_t{64}),
              al_sym("klen0"),
              int64_t{0}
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
            al_sym("$x2"),
            al_sym("ok"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("key")), int64_t{2}),
            al_sym("om"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("msg")), int64_t{2}),
            al_sym("oo"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2})
          )
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_hmac_sha1_raw",
          sexp(al_sym("+"), al_sym("ok"), int64_t{16}),
          sexp(al_sym("$x6"), al_sym("ok"), int64_t{8}),
          sexp(al_sym("+"), al_sym("om"), int64_t{16}),
          sexp(al_sym("$x6"), al_sym("om"), int64_t{8}),
          sexp(al_sym("+"), al_sym("oo"), int64_t{16})
        ),
        sexp(al_sym("ret"), al_sym("out"))
      )
    )
  ));
}

/// Generated routine `rt_w1d_aes_dec_planes(rkp, nr, pl)`: constant-time 4-block bitsliced AES decryption in place.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_aes_dec_planes_routine() {
  return al_list(al_sym("routine"), "rt_w1d_aes_dec_planes", sexp(
    sexp(al_sym("rkp"), al_sym("ptr")),
    sexp(al_sym("nr"), al_sym("i64")),
    sexp(al_sym("pl"), al_sym("ptr"))
  ), al_sym("->"), nullptr, sexp(al_sym("attrs"), al_sym("noguard")), al_list(al_sym("let*"), sexp(
    sexp(al_sym("top"), al_sym("i64"), sexp(al_sym("shl"), al_sym("nr"), int64_t{6})),
    sexp(al_sym("r"), al_sym("i64"), sexp(al_sym("-"), al_sym("nr"), int64_t{1}))
  ), sexp(
    al_sym("store"),
    al_sym("i64"),
    al_sym("pl"),
    int64_t{0},
    sexp(
      al_sym("xor"),
      sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{0}),
      sexp(al_sym("load"), al_sym("i64"), al_sym("rkp"), al_sym("top"))
    )
  ), sexp(
    al_sym("store"),
    al_sym("i64"),
    al_sym("pl"),
    int64_t{8},
    sexp(
      al_sym("xor"),
      sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{8}),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        al_sym("rkp"),
        sexp(al_sym("+"), al_sym("top"), int64_t{8})
      )
    )
  ), sexp(
    al_sym("store"),
    al_sym("i64"),
    al_sym("pl"),
    int64_t{16},
    sexp(
      al_sym("xor"),
      sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{16}),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        al_sym("rkp"),
        sexp(al_sym("+"), al_sym("top"), int64_t{16})
      )
    )
  ), sexp(
    al_sym("store"),
    al_sym("i64"),
    al_sym("pl"),
    int64_t{24},
    sexp(
      al_sym("xor"),
      sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{24}),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        al_sym("rkp"),
        sexp(al_sym("+"), al_sym("top"), int64_t{24})
      )
    )
  ), sexp(
    al_sym("store"),
    al_sym("i64"),
    al_sym("pl"),
    int64_t{32},
    sexp(
      al_sym("xor"),
      sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{32}),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        al_sym("rkp"),
        sexp(al_sym("+"), al_sym("top"), int64_t{32})
      )
    )
  ), sexp(
    al_sym("store"),
    al_sym("i64"),
    al_sym("pl"),
    int64_t{40},
    sexp(
      al_sym("xor"),
      sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{40}),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        al_sym("rkp"),
        sexp(al_sym("+"), al_sym("top"), int64_t{40})
      )
    )
  ), sexp(
    al_sym("store"),
    al_sym("i64"),
    al_sym("pl"),
    int64_t{48},
    sexp(
      al_sym("xor"),
      sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{48}),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        al_sym("rkp"),
        sexp(al_sym("+"), al_sym("top"), int64_t{48})
      )
    )
  ), sexp(
    al_sym("store"),
    al_sym("i64"),
    al_sym("pl"),
    int64_t{56},
    sexp(
      al_sym("xor"),
      sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{56}),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        al_sym("rkp"),
        sexp(al_sym("+"), al_sym("top"), int64_t{56})
      )
    )
  ), al_list(al_sym("while"), sexp(al_sym(">="), al_sym("r"), int64_t{0}), al_list(
    al_sym("let*"),
    al_cons(sexp(al_sym("ro"), al_sym("i64"), sexp(al_sym("shl"), al_sym("r"), int64_t{6})), xa_air_rt_w1d_aes_plane_binds("q", int64_t{1}, int64_t{0}, nullptr)),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      al_sym("pl"),
      int64_t{0},
      sexp(
        al_sym("xor"),
        sexp(al_sym("xor"), al_sym("q7"), al_sym("q5")),
        sexp(al_sym("xor"), al_sym("q2"), int64_t{-1})
      )
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      al_sym("pl"),
      int64_t{8},
      sexp(al_sym("xor"), sexp(al_sym("xor"), al_sym("q0"), al_sym("q6")), al_sym("q3"))
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      al_sym("pl"),
      int64_t{16},
      sexp(
        al_sym("xor"),
        sexp(al_sym("xor"), al_sym("q1"), al_sym("q7")),
        sexp(al_sym("xor"), al_sym("q4"), int64_t{-1})
      )
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      al_sym("pl"),
      int64_t{24},
      sexp(al_sym("xor"), sexp(al_sym("xor"), al_sym("q2"), al_sym("q0")), al_sym("q5"))
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      al_sym("pl"),
      int64_t{32},
      sexp(al_sym("xor"), sexp(al_sym("xor"), al_sym("q3"), al_sym("q1")), al_sym("q6"))
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      al_sym("pl"),
      int64_t{40},
      sexp(al_sym("xor"), sexp(al_sym("xor"), al_sym("q4"), al_sym("q2")), al_sym("q7"))
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      al_sym("pl"),
      int64_t{48},
      sexp(al_sym("xor"), sexp(al_sym("xor"), al_sym("q5"), al_sym("q3")), al_sym("q0"))
    ),
    sexp(
      al_sym("store"),
      al_sym("i64"),
      al_sym("pl"),
      int64_t{56},
      sexp(al_sym("xor"), sexp(al_sym("xor"), al_sym("q6"), al_sym("q4")), al_sym("q1"))
    ),
    sexp(al_sym("call-void"), "rt_w1d_aes_bp_sbox_planes", al_sym("pl"), int64_t{-1}),
    al_list(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("s0"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{0})
        ),
        sexp(
          al_sym("s1"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{8})
        ),
        sexp(
          al_sym("s2"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{16})
        ),
        sexp(
          al_sym("s3"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{24})
        ),
        sexp(
          al_sym("s4"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{32})
        ),
        sexp(
          al_sym("s5"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{40})
        ),
        sexp(
          al_sym("s6"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{48})
        ),
        sexp(
          al_sym("s7"),
          al_sym("i64"),
          sexp(al_sym("load"), al_sym("i64"), al_sym("pl"), int64_t{56})
        ),
        sexp(
          al_sym("c0"),
          al_sym("i64"),
          sexp(
            al_sym("xor"),
            sexp(
              al_sym("xor"),
              sexp(al_sym("xor"), al_sym("s7"), al_sym("s5")),
              sexp(al_sym("xor"), al_sym("s2"), int64_t{-1})
            ),
            sexp(al_sym("load"), al_sym("i64"), al_sym("rkp"), al_sym("ro"))
          )
        ),
        sexp(
          al_sym("c1"),
          al_sym("i64"),
          sexp(
            al_sym("xor"),
            sexp(al_sym("xor"), sexp(al_sym("xor"), al_sym("s0"), al_sym("s6")), al_sym("s3")),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              al_sym("rkp"),
              sexp(al_sym("+"), al_sym("ro"), int64_t{8})
            )
          )
        ),
        sexp(
          al_sym("c2"),
          al_sym("i64"),
          sexp(
            al_sym("xor"),
            sexp(
              al_sym("xor"),
              sexp(al_sym("xor"), al_sym("s1"), al_sym("s7")),
              sexp(al_sym("xor"), al_sym("s4"), int64_t{-1})
            ),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              al_sym("rkp"),
              sexp(al_sym("+"), al_sym("ro"), int64_t{16})
            )
          )
        ),
        sexp(
          al_sym("c3"),
          al_sym("i64"),
          sexp(
            al_sym("xor"),
            sexp(al_sym("xor"), sexp(al_sym("xor"), al_sym("s2"), al_sym("s0")), al_sym("s5")),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              al_sym("rkp"),
              sexp(al_sym("+"), al_sym("ro"), int64_t{24})
            )
          )
        ),
        sexp(
          al_sym("c4"),
          al_sym("i64"),
          sexp(
            al_sym("xor"),
            sexp(al_sym("xor"), sexp(al_sym("xor"), al_sym("s3"), al_sym("s1")), al_sym("s6")),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              al_sym("rkp"),
              sexp(al_sym("+"), al_sym("ro"), int64_t{32})
            )
          )
        ),
        sexp(
          al_sym("c5"),
          al_sym("i64"),
          sexp(
            al_sym("xor"),
            sexp(al_sym("xor"), sexp(al_sym("xor"), al_sym("s4"), al_sym("s2")), al_sym("s7")),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              al_sym("rkp"),
              sexp(al_sym("+"), al_sym("ro"), int64_t{40})
            )
          )
        ),
        sexp(
          al_sym("c6"),
          al_sym("i64"),
          sexp(
            al_sym("xor"),
            sexp(al_sym("xor"), sexp(al_sym("xor"), al_sym("s5"), al_sym("s3")), al_sym("s0")),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              al_sym("rkp"),
              sexp(al_sym("+"), al_sym("ro"), int64_t{48})
            )
          )
        ),
        sexp(
          al_sym("c7"),
          al_sym("i64"),
          sexp(
            al_sym("xor"),
            sexp(al_sym("xor"), sexp(al_sym("xor"), al_sym("s6"), al_sym("s4")), al_sym("s1")),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              al_sym("rkp"),
              sexp(al_sym("+"), al_sym("ro"), int64_t{56})
            )
          )
        )
      ),
      al_list(
        al_sym("if"),
        sexp(al_sym(">"), al_sym("r"), int64_t{0}),
        al_cons(al_sym("let*"), al_cons(xa_append_fast(
          xa_air_rt_w1d_aes_plane_binds("d", int64_t{4}, int64_t{0}, nullptr),
          xa_append_fast(
            sexp(
              sexp(al_sym("b0"), al_sym("i64"), sexp(al_sym("xor"), al_sym("c0"), al_sym("d6"))),
              sexp(
                al_sym("b1"),
                al_sym("i64"),
                sexp(al_sym("xor"), al_sym("c1"), sexp(al_sym("xor"), al_sym("d7"), al_sym("d6")))
              ),
              sexp(
                al_sym("b2"),
                al_sym("i64"),
                sexp(al_sym("xor"), al_sym("c2"), sexp(al_sym("xor"), al_sym("d0"), al_sym("d7")))
              ),
              sexp(
                al_sym("b3"),
                al_sym("i64"),
                sexp(al_sym("xor"), al_sym("c3"), sexp(al_sym("xor"), al_sym("d1"), al_sym("d6")))
              ),
              sexp(
                al_sym("b4"),
                al_sym("i64"),
                sexp(
                  al_sym("xor"),
                  al_sym("c4"),
                  sexp(al_sym("xor"), sexp(al_sym("xor"), al_sym("d2"), al_sym("d7")), al_sym("d6"))
                )
              ),
              sexp(
                al_sym("b5"),
                al_sym("i64"),
                sexp(al_sym("xor"), al_sym("c5"), sexp(al_sym("xor"), al_sym("d3"), al_sym("d7")))
              ),
              sexp(al_sym("b6"), al_sym("i64"), sexp(al_sym("xor"), al_sym("c6"), al_sym("d4"))),
              sexp(al_sym("b7"), al_sym("i64"), sexp(al_sym("xor"), al_sym("c7"), al_sym("d5")))
            ),
            xa_append_fast(
              xa_air_rt_w1d_aes_plane_binds("v", int64_t{3}, int64_t{0}, nullptr),
              sexp(
                sexp(al_sym("t0"), al_sym("i64"), sexp(al_sym("xor"), al_sym("b0"), al_sym("v0"))),
                sexp(al_sym("t1"), al_sym("i64"), sexp(al_sym("xor"), al_sym("b1"), al_sym("v1"))),
                sexp(al_sym("t2"), al_sym("i64"), sexp(al_sym("xor"), al_sym("b2"), al_sym("v2"))),
                sexp(al_sym("t3"), al_sym("i64"), sexp(al_sym("xor"), al_sym("b3"), al_sym("v3"))),
                sexp(al_sym("t4"), al_sym("i64"), sexp(al_sym("xor"), al_sym("b4"), al_sym("v4"))),
                sexp(al_sym("t5"), al_sym("i64"), sexp(al_sym("xor"), al_sym("b5"), al_sym("v5"))),
                sexp(al_sym("t6"), al_sym("i64"), sexp(al_sym("xor"), al_sym("b6"), al_sym("v6"))),
                sexp(al_sym("t7"), al_sym("i64"), sexp(al_sym("xor"), al_sym("b7"), al_sym("v7")))
              )
            )
          )
        ), xa_air_rt_w1d_aes_mc_stores(nullptr, int64_t{0}, nullptr))),
        sexp(
          al_sym("progn"),
          sexp(al_sym("store"), al_sym("i64"), al_sym("pl"), int64_t{0}, al_sym("c0")),
          sexp(al_sym("store"), al_sym("i64"), al_sym("pl"), int64_t{8}, al_sym("c1")),
          sexp(al_sym("store"), al_sym("i64"), al_sym("pl"), int64_t{16}, al_sym("c2")),
          sexp(al_sym("store"), al_sym("i64"), al_sym("pl"), int64_t{24}, al_sym("c3")),
          sexp(al_sym("store"), al_sym("i64"), al_sym("pl"), int64_t{32}, al_sym("c4")),
          sexp(al_sym("store"), al_sym("i64"), al_sym("pl"), int64_t{40}, al_sym("c5")),
          sexp(al_sym("store"), al_sym("i64"), al_sym("pl"), int64_t{48}, al_sym("c6")),
          sexp(al_sym("store"), al_sym("i64"), al_sym("pl"), int64_t{56}, al_sym("c7"))
        )
      )
    )
  ), sexp(al_sym("set!"), al_sym("r"), sexp(al_sym("-"), al_sym("r"), int64_t{1})))));
}

/// Portable constant-time bitsliced AES-128/256 inverse block cipher and ECB builtins.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_aes_blk_sw() {
  return al_cons(xa_air_rt_w1d_aes_dec_planes_routine(), sexp(
    sexp(
      al_sym("routine"),
      "rt_w1d_aes_dec_sw",
      sexp(
        sexp(al_sym("rk"), al_sym("ptr")),
        sexp(al_sym("$x7"), al_sym("nr"), al_sym("inp"), al_sym("outp"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("rkp"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{960})),
          sexp(al_sym("pl"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{64}))
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_aes_pack_rk",
          al_sym("rk"),
          al_sym("nr"),
          al_sym("rkp")
        ),
        sexp(al_sym("call-void"), "rt_w1d_aes_pack1", al_sym("inp"), al_sym("pl"), int64_t{0}),
        sexp(
          al_sym("call-void"),
          "rt_w1d_aes_dec_planes",
          al_sym("rkp"),
          al_sym("nr"),
          al_sym("pl")
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_aes_unpack1",
          al_sym("pl"),
          int64_t{0},
          al_sym("outp")
        ),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("pl"), int64_t{64}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("rkp"), int64_t{960})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_aes_ecb_dec_sw_run",
      sexp(sexp(al_sym("$x7"), al_sym("kp"), al_sym("nr"), al_sym("bp"), al_sym("op"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("noinline")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("rk"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{240}))),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("nr"), int64_t{14}),
          sexp(al_sym("call-void"), "rt_w1d_aes256_expand_sw", al_sym("kp"), al_sym("rk")),
          sexp(al_sym("call-void"), "rt_w1d_aes128_expand_sw", al_sym("kp"), al_sym("rk"))
        ),
        sexp(
          al_sym("call-void"),
          "rt_w1d_aes_dec_sw",
          al_sym("rk"),
          al_sym("nr"),
          al_sym("bp"),
          al_sym("op")
        ),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("rk"), int64_t{240})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_aes_ecb_op",
      sexp(
        sexp(al_sym("key"), al_sym("val")),
        sexp(al_sym("blk"), al_sym("val")),
        sexp(al_sym("$x7"), al_sym("klen"), al_sym("isdec"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("wk"),
          sexp(al_sym("val->i64"), al_sym("key")),
          al_sym("wb"),
          sexp(al_sym("val->i64"), al_sym("blk"))
        ),
        sexp(
          al_sym("$x11"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wk"), int64_t{7}), int64_t{2}),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wb"), int64_t{7}), int64_t{2})
          ),
          sexp(al_sym("call-void"), "rt_err_not_str"),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("$x11"),
          sexp(
            al_sym("!="),
            sexp(al_sym("$x6"), sexp(al_sym("-"), al_sym("wk"), int64_t{2}), int64_t{8}),
            al_sym("klen")
          ),
          sexp(
            al_sym("$x13"),
            al_sym("isdec"),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("klen"), int64_t{32}),
              sexp(
                al_sym("call-void"),
                "rt_fatal_str",
                sexp(al_sym("data"), "rt_d_aes256_ecb_bad_key")
              ),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_aead_bad_key"))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("klen"), int64_t{32}),
              sexp(
                al_sym("call-void"),
                "rt_fatal_str",
                sexp(al_sym("data"), "rt_d_aes256_dec_bad_key")
              ),
              sexp(
                al_sym("call-void"),
                "rt_fatal_str",
                sexp(al_sym("data"), "rt_d_aes128_dec_bad_key")
              )
            )
          ),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("$x11"),
          sexp(
            al_sym("!="),
            sexp(al_sym("$x6"), sexp(al_sym("-"), al_sym("wb"), int64_t{2}), int64_t{8}),
            int64_t{16}
          ),
          sexp(
            al_sym("$x13"),
            al_sym("isdec"),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("klen"), int64_t{32}),
              sexp(
                al_sym("call-void"),
                "rt_fatal_str",
                sexp(al_sym("data"), "rt_d_aes256_ecb_bad_blk")
              ),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_aead_bad_blk"))
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("klen"), int64_t{32}),
              sexp(
                al_sym("call-void"),
                "rt_fatal_str",
                sexp(al_sym("data"), "rt_d_aes256_dec_bad_blk")
              ),
              sexp(
                al_sym("call-void"),
                "rt_fatal_str",
                sexp(al_sym("data"), "rt_d_aes128_dec_bad_blk")
              )
            )
          ),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(al_sym("call-void"), "rt_w1d_sb_charge", int64_t{1})
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("out"), al_sym("val"), sexp(al_sym("call"), "rt_str_alloc", int64_t{16})),
            sexp(
              al_sym("$x2"),
              al_sym("kp"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("key")), int64_t{2}),
                int64_t{16}
              ),
              al_sym("bp"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("blk")), int64_t{2}),
                int64_t{16}
              ),
              al_sym("op"),
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2}),
                int64_t{16}
              ),
              al_sym("nr"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("klen"), int64_t{32}),
                int64_t{14},
                int64_t{10}
              ),
              al_sym("fl"),
              sexp(al_sym("call"), "rt_w1d_aead_hw_flags")
            )
          ),
          sexp(
            al_sym("$x12"),
            sexp(al_sym("and"), al_sym("fl"), int64_t{2}),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{40}))),
              sexp(
                al_sym("$x3"),
                al_sym("ctx"),
                int64_t{0},
                al_sym("kp"),
                int64_t{8},
                al_sym("bp"),
                int64_t{16},
                al_sym("op"),
                int64_t{24},
                al_sym("nr"),
                int64_t{32},
                al_sym("isdec")
              ),
              sexp(al_sym("call"), "rt_aead_aes_ecb_hw", sexp(al_sym("ptr->i64"), al_sym("ctx")))
            ),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("$x12"),
                al_sym("isdec"),
                sexp(
                  al_sym("call-void"),
                  "rt_w1d_aes_ecb_dec_sw_run",
                  al_sym("kp"),
                  al_sym("nr"),
                  al_sym("bp"),
                  al_sym("op")
                ),
                sexp(
                  al_sym("call-void"),
                  "rt_w1d_aes_ecb_enc_sw_run",
                  al_sym("kp"),
                  al_sym("nr"),
                  al_sym("bp"),
                  al_sym("op")
                )
              ),
              sexp(al_sym("call-void"), "rt_w1d_aes_scrub_stack")
            )
          ),
          sexp(al_sym("ret"), al_sym("out"))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_bytes_aes256_ecb_block",
      sexp(sexp(al_sym("key"), al_sym("val")), sexp(al_sym("blk"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("tailcall"),
        "rt_w1d_aes_ecb_op",
        al_sym("key"),
        al_sym("blk"),
        int64_t{32},
        int64_t{0}
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_bytes_aes128_ecb_decrypt_block",
      sexp(sexp(al_sym("key"), al_sym("val")), sexp(al_sym("blk"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("tailcall"),
        "rt_w1d_aes_ecb_op",
        al_sym("key"),
        al_sym("blk"),
        int64_t{16},
        int64_t{1}
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_bytes_aes256_ecb_decrypt_block",
      sexp(sexp(al_sym("key"), al_sym("val")), sexp(al_sym("blk"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("tailcall"),
        "rt_w1d_aes_ecb_op",
        al_sym("key"),
        al_sym("blk"),
        int64_t{32},
        int64_t{1}
      )
    )
  ));
}

/// AES-128 CBC-MAC and AES-128 CTR32BE runtime builtins (`bytes-aes128-cbc-mac`, `bytes-aes128-ctr32be`).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_aes_mode_builtins() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w1d_aes_cbcmac_sw_run",
      sexp(sexp(al_sym("$x7"), al_sym("kp"), al_sym("bp"), al_sym("blen"), al_sym("op"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("noinline")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("optr"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("op"))),
          sexp(al_sym("rk"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{176})),
          sexp(al_sym("rkp"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{704})),
          sexp(al_sym("pl"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{64})),
          sexp(al_sym("tmp"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(al_sym("pos"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("call-void"), "rt_w1d_aes128_expand_sw", al_sym("kp"), al_sym("rk")),
        sexp(
          al_sym("call-void"),
          "rt_w1d_aes_pack_rk",
          al_sym("rk"),
          int64_t{10},
          al_sym("rkp")
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("pos"), al_sym("blen")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("cur"),
                al_sym("ptr"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("bp"), al_sym("pos")))
              )
            ),
            sexp(
              al_sym("$x3"),
              al_sym("tmp"),
              int64_t{0},
              sexp(
                al_sym("xor"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("optr"), int64_t{0}),
                sexp(al_sym("load"), al_sym("i64"), al_sym("cur"), int64_t{0})
              ),
              int64_t{8},
              sexp(
                al_sym("xor"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("optr"), int64_t{8}),
                sexp(al_sym("load"), al_sym("i64"), al_sym("cur"), int64_t{8})
              )
            ),
            sexp(
              al_sym("call-void"),
              "rt_w1d_aes_pack1",
              sexp(al_sym("ptr->i64"), al_sym("tmp")),
              al_sym("pl"),
              int64_t{0}
            ),
            sexp(
              al_sym("call-void"),
              "rt_w1d_aes_enc_planes",
              al_sym("rkp"),
              int64_t{10},
              al_sym("pl")
            ),
            sexp(al_sym("call-void"), "rt_w1d_aes_unpack1", al_sym("pl"), int64_t{0}, al_sym("op"))
          ),
          sexp(al_sym("$x23"), al_sym("pos"), int64_t{16})
        ),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("tmp"), int64_t{16}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("pl"), int64_t{64}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("rkp"), int64_t{704}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("rk"), int64_t{176})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w1d_aes_ctr_sw_run",
      sexp(
        sexp(
          al_sym("$x7"),
          al_sym("kp"),
          al_sym("ivp"),
          al_sym("dp"),
          al_sym("dlen"),
          al_sym("op")
        )
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("noinline")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("rk"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{176})),
          sexp(al_sym("rkp"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{704})),
          sexp(al_sym("pl"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{64})),
          sexp(al_sym("ctr"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16})),
          sexp(al_sym("ks"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{64})),
          sexp(al_sym("pos"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("call-void"), "rt_w1d_aes128_expand_sw", al_sym("kp"), al_sym("rk")),
        sexp(
          al_sym("call-void"),
          "rt_w1d_aes_pack_rk",
          al_sym("rk"),
          int64_t{10},
          al_sym("rkp")
        ),
        sexp(
          al_sym("memcpy"),
          al_sym("ctr"),
          sexp(al_sym("i64->ptr"), al_sym("ivp")),
          int64_t{16}
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("pos"), al_sym("dlen")),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("rem"),
              sexp(al_sym("-"), al_sym("dlen"), al_sym("pos")),
              al_sym("nb0"),
              sexp(al_sym("shr"), sexp(al_sym("+"), al_sym("rem"), int64_t{15}), int64_t{4}),
              al_sym("nb"),
              sexp(
                al_sym("if"),
                sexp(al_sym(">"), al_sym("nb0"), int64_t{4}),
                int64_t{4},
                al_sym("nb0")
              ),
              al_sym("l"),
              int64_t{0}
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("l"), al_sym("nb")),
              sexp(
                al_sym("call-void"),
                "rt_w1d_aes_pack1",
                sexp(al_sym("ptr->i64"), al_sym("ctr")),
                al_sym("pl"),
                sexp(al_sym("shl"), al_sym("l"), int64_t{4})
              ),
              sexp(
                al_sym("store"),
                al_sym("i32"),
                al_sym("ctr"),
                int64_t{12},
                sexp(
                  al_sym("bswap32"),
                  sexp(
                    al_sym("trunc"),
                    al_sym("i32"),
                    sexp(
                      al_sym("+"),
                      sexp(
                        al_sym("zext"),
                        al_sym("i64"),
                        sexp(al_sym("bswap32"), sexp(al_sym("load"), al_sym("i32"), al_sym("ctr"), int64_t{12}))
                      ),
                      int64_t{1}
                    )
                  )
                )
              ),
              sexp(al_sym("$x23"), al_sym("l"), int64_t{1})
            ),
            sexp(
              al_sym("call-void"),
              "rt_w1d_aes_enc_planes",
              al_sym("rkp"),
              int64_t{10},
              al_sym("pl")
            ),
            sexp(al_sym("set!"), al_sym("l"), int64_t{0}),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("l"), al_sym("nb")),
              sexp(
                al_sym("call-void"),
                "rt_w1d_aes_unpack1",
                al_sym("pl"),
                sexp(al_sym("shl"), al_sym("l"), int64_t{4}),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("ptr->i64"), al_sym("ks")),
                  sexp(al_sym("shl"), al_sym("l"), int64_t{4})
                )
              ),
              sexp(al_sym("$x23"), al_sym("l"), int64_t{1})
            ),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("chunk"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">="), al_sym("rem"), int64_t{64}),
                  int64_t{64},
                  al_sym("rem")
                ),
                al_sym("j"),
                int64_t{0}
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym("<="), sexp(al_sym("+"), al_sym("j"), int64_t{8}), al_sym("chunk")),
                sexp(
                  al_sym("store"),
                  al_sym("i64"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), al_sym("op"), sexp(al_sym("+"), al_sym("pos"), al_sym("j")))
                  ),
                  int64_t{0},
                  sexp(
                    al_sym("xor"),
                    sexp(
                      al_sym("$x6"),
                      sexp(al_sym("+"), al_sym("dp"), sexp(al_sym("+"), al_sym("pos"), al_sym("j"))),
                      int64_t{0}
                    ),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("ks"), al_sym("j"))
                  )
                ),
                sexp(al_sym("$x23"), al_sym("j"), int64_t{8})
              ),
              sexp(
                al_sym("while"),
                sexp(al_sym("<"), al_sym("j"), al_sym("chunk")),
                sexp(
                  al_sym("$x4"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), al_sym("op"), sexp(al_sym("+"), al_sym("pos"), al_sym("j")))
                  ),
                  int64_t{0},
                  sexp(
                    al_sym("xor"),
                    sexp(
                      al_sym("$x5"),
                      sexp(
                        al_sym("i64->ptr"),
                        sexp(al_sym("+"), al_sym("dp"), sexp(al_sym("+"), al_sym("pos"), al_sym("j")))
                      ),
                      int64_t{0}
                    ),
                    sexp(al_sym("$x5"), al_sym("ks"), al_sym("j"))
                  )
                ),
                sexp(al_sym("$x23"), al_sym("j"), int64_t{1})
              ),
              sexp(al_sym("$x23"), al_sym("pos"), al_sym("chunk"))
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("ctr"), int64_t{16}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("ks"), int64_t{64}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("pl"), int64_t{64}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("rkp"), int64_t{704}),
        sexp(al_sym("call-void"), "rt_w1d_aead_zero_buf", al_sym("rk"), int64_t{176})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_bytes_aes128_cbc_mac",
      sexp(
        sexp(al_sym("key"), al_sym("val")),
        sexp(al_sym("iv"), al_sym("val")),
        sexp(al_sym("blks"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("wk"),
          sexp(al_sym("val->i64"), al_sym("key")),
          al_sym("wi"),
          sexp(al_sym("val->i64"), al_sym("iv")),
          al_sym("wb"),
          sexp(al_sym("val->i64"), al_sym("blks"))
        ),
        sexp(
          al_sym("$x11"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wk"), int64_t{7}), int64_t{2}),
            sexp(
              al_sym("or"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{2}),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wb"), int64_t{7}), int64_t{2})
            )
          ),
          sexp(al_sym("call-void"), "rt_err_not_str"),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("$x11"),
          sexp(
            al_sym("!="),
            sexp(al_sym("$x6"), sexp(al_sym("-"), al_sym("wk"), int64_t{2}), int64_t{8}),
            int64_t{16}
          ),
          sexp(
            al_sym("call-void"),
            "rt_fatal_str",
            sexp(al_sym("data"), "rt_d_aes128_cbc_bad_key")
          ),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("ilen"),
            sexp(al_sym("$x6"), sexp(al_sym("-"), al_sym("wi"), int64_t{2}), int64_t{8}),
            al_sym("blen"),
            sexp(al_sym("$x6"), sexp(al_sym("-"), al_sym("wb"), int64_t{2}), int64_t{8})
          ),
          sexp(
            al_sym("$x11"),
            sexp(al_sym("!="), al_sym("ilen"), int64_t{16}),
            sexp(
              al_sym("call-void"),
              "rt_fatal_str",
              sexp(al_sym("data"), "rt_d_aes128_cbc_bad_iv")
            ),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("$x11"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("blen"), int64_t{15}), int64_t{0}),
            sexp(
              al_sym("call-void"),
              "rt_fatal_str",
              sexp(al_sym("data"), "rt_d_aes128_cbc_bad_blks")
            ),
            sexp(al_sym("ret"), sexp(nullptr))
          ),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("nblks"), sexp(al_sym("shr"), al_sym("blen"), int64_t{4})),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
              sexp(
                al_sym("call-void"),
                "rt_w1d_sb_charge",
                sexp(al_sym("+"), int64_t{1}, al_sym("nblks"))
              )
            ),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(al_sym("out"), al_sym("val"), sexp(al_sym("call"), "rt_str_alloc", int64_t{16})),
                sexp(
                  al_sym("$x2"),
                  al_sym("kp"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("key")), int64_t{2}),
                    int64_t{16}
                  ),
                  al_sym("ivp"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("iv")), int64_t{2}),
                    int64_t{16}
                  ),
                  al_sym("bp"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("blks")), int64_t{2}),
                    int64_t{16}
                  ),
                  al_sym("op"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2}),
                    int64_t{16}
                  ),
                  al_sym("fl"),
                  sexp(al_sym("call"), "rt_w1d_aead_hw_flags")
                )
              ),
              sexp(
                al_sym("$x12"),
                sexp(al_sym("and"), al_sym("fl"), int64_t{2}),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{40}))),
                  sexp(
                    al_sym("$x3"),
                    al_sym("ctx"),
                    int64_t{0},
                    al_sym("kp"),
                    int64_t{8},
                    al_sym("ivp"),
                    int64_t{16},
                    al_sym("bp"),
                    int64_t{24},
                    al_sym("nblks"),
                    int64_t{32},
                    al_sym("op")
                  ),
                  sexp(
                    al_sym("call"),
                    "rt_aead_aes128_cbcmac_hw",
                    sexp(al_sym("ptr->i64"), al_sym("ctx"))
                  )
                ),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("memcpy"),
                    sexp(al_sym("i64->ptr"), al_sym("op")),
                    sexp(al_sym("i64->ptr"), al_sym("ivp")),
                    int64_t{16}
                  ),
                  sexp(
                    al_sym("$x11"),
                    sexp(al_sym(">"), al_sym("nblks"), int64_t{0}),
                    sexp(
                      al_sym("call-void"),
                      "rt_w1d_aes_cbcmac_sw_run",
                      al_sym("kp"),
                      al_sym("bp"),
                      al_sym("blen"),
                      al_sym("op")
                    ),
                    sexp(al_sym("call-void"), "rt_w1d_aes_scrub_stack")
                  )
                )
              ),
              sexp(al_sym("ret"), al_sym("out"))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_bytes_aes128_ctr32be",
      sexp(
        sexp(al_sym("key"), al_sym("val")),
        sexp(al_sym("iv"), al_sym("val")),
        sexp(al_sym("data"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("wk"),
          sexp(al_sym("val->i64"), al_sym("key")),
          al_sym("wi"),
          sexp(al_sym("val->i64"), al_sym("iv")),
          al_sym("wd"),
          sexp(al_sym("val->i64"), al_sym("data"))
        ),
        sexp(
          al_sym("$x11"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wk"), int64_t{7}), int64_t{2}),
            sexp(
              al_sym("or"),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wi"), int64_t{7}), int64_t{2}),
              sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wd"), int64_t{7}), int64_t{2})
            )
          ),
          sexp(al_sym("call-void"), "rt_err_not_str"),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("$x11"),
          sexp(
            al_sym("!="),
            sexp(al_sym("$x6"), sexp(al_sym("-"), al_sym("wk"), int64_t{2}), int64_t{8}),
            int64_t{16}
          ),
          sexp(
            al_sym("call-void"),
            "rt_fatal_str",
            sexp(al_sym("data"), "rt_d_aes128_ctr_bad_key")
          ),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("$x11"),
          sexp(
            al_sym("!="),
            sexp(al_sym("$x6"), sexp(al_sym("-"), al_sym("wi"), int64_t{2}), int64_t{8}),
            int64_t{16}
          ),
          sexp(
            al_sym("call-void"),
            "rt_fatal_str",
            sexp(al_sym("data"), "rt_d_aes128_ctr_bad_iv")
          ),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("dlen"),
            sexp(al_sym("$x6"), sexp(al_sym("-"), al_sym("wd"), int64_t{2}), int64_t{8})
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
            al_sym("$x14"),
            sexp(al_sym("=="), al_sym("dlen"), int64_t{0}),
            sexp(al_sym("call"), "rt_str_alloc", int64_t{0})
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
                al_sym("$x2"),
                al_sym("kp"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("key")), int64_t{2}),
                  int64_t{16}
                ),
                al_sym("ivp"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("iv")), int64_t{2}),
                  int64_t{16}
                ),
                al_sym("dp"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("data")), int64_t{2}),
                  int64_t{16}
                ),
                al_sym("op"),
                sexp(
                  al_sym("+"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{2}),
                  int64_t{16}
                ),
                al_sym("fl"),
                sexp(al_sym("call"), "rt_w1d_aead_hw_flags")
              )
            ),
            sexp(
              al_sym("$x12"),
              sexp(al_sym("and"), al_sym("fl"), int64_t{2}),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("ctx"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{40}))),
                sexp(
                  al_sym("$x3"),
                  al_sym("ctx"),
                  int64_t{0},
                  al_sym("kp"),
                  int64_t{8},
                  al_sym("ivp"),
                  int64_t{16},
                  al_sym("dp"),
                  int64_t{24},
                  al_sym("dlen"),
                  int64_t{32},
                  al_sym("op")
                ),
                sexp(al_sym("call"), "rt_aead_aes128_ctr_hw", sexp(al_sym("ptr->i64"), al_sym("ctx")))
              ),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("call-void"),
                  "rt_w1d_aes_ctr_sw_run",
                  al_sym("kp"),
                  al_sym("ivp"),
                  al_sym("dp"),
                  al_sym("dlen"),
                  al_sym("op")
                ),
                sexp(al_sym("call-void"), "rt_w1d_aes_scrub_stack")
              )
            ),
            sexp(al_sym("ret"), al_sym("out"))
          )
        )
      )
    )
  );
}

/// Readable lazy Alien-S v2 specs (part 1: error trap, AES block helper, feed, and CBC-MAC core) for AES-128-CCM*.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_aes_ccm_core_specs() {
  return sexp(
    sexp(
      "rt_w1d_ccm_bad",
      nullptr,
      sexp(al_sym("val")),
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("noreturn")),
      "(routine \"rt_w1d_ccm_bad\" () -> (val) (attrs noguard noreturn)\n        (call-void \"rt_fatal_str\" (data \"rt_d_aes128_ccm_bad\")) (ret (nil)))"
    ),
    sexp(
      "rt_w1d_ccm_aes",
      sexp(
        sexp(al_sym("kp"), al_sym("i64")),
        sexp(al_sym("ivp"), al_sym("i64")),
        sexp(al_sym("dp"), al_sym("i64")),
        sexp(al_sym("n"), al_sym("i64")),
        sexp(al_sym("op"), al_sym("i64")),
        sexp(al_sym("fl"), al_sym("i64"))
      ),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_w1d_ccm_aes\" ((kp i64) (ivp i64) (dp i64) (n i64) (op i64) (fl i64)) -> () (attrs noguard)\n        (if (<= n 0) (ret))\n        (if (!= (and fl 256) 0)\n          (if (!= (and fl 2) 0)\n            (let ((ctx ptr (alloca 40)))\n              (store i64 ctx 0 kp) (store i64 ctx 8 ivp) (store i64 ctx 16 dp) (store i64 ctx 24 n) (store i64 ctx 32 ivp)\n              (call \"rt_aead_aes128_cbcmac_hw\" (ptr->i64 ctx)))\n            (call-void \"rt_w1d_aes_cbcmac_sw_run\" kp dp (shl n 4) ivp))\n          (if (!= (and fl 2) 0)\n            (let ((ctx ptr (alloca 40)))\n              (store i64 ctx 0 kp) (store i64 ctx 8 ivp) (store i64 ctx 16 dp) (store i64 ctx 24 n) (store i64 ctx 32 op)\n              (call \"rt_aead_aes128_ctr_hw\" (ptr->i64 ctx)))\n            (call-void \"rt_w1d_aes_ctr_sw_run\" kp ivp dp n op))))"
    ),
    sexp(
      "rt_w1d_ccm_feed",
      sexp(
        sexp(al_sym("kp"), al_sym("i64")),
        sexp(al_sym("out16"), al_sym("i64")),
        sexp(al_sym("bp"), al_sym("i64")),
        sexp(al_sym("len"), al_sym("i64")),
        sexp(al_sym("fl"), al_sym("i64"))
      ),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_w1d_ccm_feed\" ((kp i64) (out16 i64) (bp i64) (len i64) (fl i64)) -> () (attrs noguard)\n        (let* ((nf i64 (shr len 4)) (tl i64 (and len 15)) (mfl i64 (or fl 256)))\n          (if (> nf 0) (call-void \"rt_w1d_ccm_aes\" kp out16 bp nf 0 mfl))\n          (if (> tl 0)\n            (let ((buf ptr (alloca 16)))\n              (store i64 buf 0 0) (store i64 buf 8 0)\n              (memcpy buf (i64->ptr (+ bp (shl nf 4))) tl)\n              (call-void \"rt_w1d_ccm_aes\" kp out16 (ptr->i64 buf) 1 0 mfl)\n              (call-void \"rt_w1d_aead_zero_buf\" buf 16)))))"
    ),
    sexp(
      "rt_w1d_ccm_mac",
      sexp(
        sexp(al_sym("args"), al_sym("ptr")),
        sexp(al_sym("out16"), al_sym("i64")),
        sexp(al_sym("fl"), al_sym("i64"))
      ),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_w1d_ccm_mac\" ((args ptr) (out16 i64) (fl i64)) -> () (attrs noguard)\n        (let* ((kp i64 (load i64 args 0)) (np i64 (load i64 args 8)) (nlen i64 (load i64 args 16))\n               (ap i64 (load i64 args 24)) (alen i64 (load i64 args 32))\n               (pp i64 (load i64 args 40)) (plen i64 (load i64 args 48)) (tlen i64 (load i64 args 56))\n               (lval i64 (- 15 nlen)) (k i64 0) (mfl i64 (or fl 256))\n               (buf ptr (alloca 16)) (bi i64 (ptr->i64 buf)))\n          (store i64 (i64->ptr out16) 0 0) (store i64 (i64->ptr out16) 8 0)\n          (store i64 buf 0 0) (store i64 buf 8 0)\n          (store i8 buf 0 (trunc i8 (or (if (> alen 0) 64 0) (or (shl (shr (- tlen 2) 1) 3) (- lval 1)))))\n          (memcpy (ptr+ buf 1) (i64->ptr np) nlen)\n          (while (< k lval)\n            (store i8 buf (- 15 k) (trunc i8 (and (shr plen (shl k 3)) 255)))\n            (set! k (+ k 1)))\n          (call-void \"rt_w1d_ccm_aes\" kp out16 bi 1 0 mfl)\n          (if (> alen 0)\n            (let* ((hlen i64 (if (< alen 65280) 2 (if (< alen 4294967296) 6 10)))\n                   (take i64 (if (< (- 16 hlen) alen) (- 16 hlen) alen)))\n              (store i64 buf 0 0) (store i64 buf 8 0)\n              (if (== hlen 2)\n                (progn\n                  (store i8 buf 0 (trunc i8 (and (shr alen 8) 255)))\n                  (store i8 buf 1 (trunc i8 (and alen 255))))\n                (if (== hlen 6)\n                  (progn\n                    (store i8 buf 0 (trunc i8 255)) (store i8 buf 1 (trunc i8 254))\n                    (store i32 buf 2 (bswap32 (trunc i32 alen))))\n                  (progn\n                    (store i8 buf 0 (trunc i8 255)) (store i8 buf 1 (trunc i8 255))\n                    (store i64 buf 2 (bswap64 alen)))))\n              (memcpy (ptr+ buf hlen) (i64->ptr ap) take)\n              (call-void \"rt_w1d_ccm_aes\" kp out16 bi 1 0 mfl)\n              (if (> alen take) (call-void \"rt_w1d_ccm_feed\" kp out16 (+ ap take) (- alen take) fl))))\n          (call-void \"rt_w1d_ccm_feed\" kp out16 pp plen fl)\n          (call-void \"rt_w1d_aead_zero_buf\" buf 16)))"
    )
  );
}

/// Readable lazy Alien-S v2 specs (part 2: fused x86-64 / portable driver and builtin entry) for AES-128-CCM*.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_aes_ccm_run_specs() {
  return sexp(
    sexp(
      "rt_w1d_ccm_mask_out",
      sexp(
        sexp(al_sym("op"), al_sym("i64")),
        sexp(al_sym("plen"), al_sym("i64")),
        sexp(al_sym("ok"), al_sym("i64"))
      ),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_w1d_ccm_mask_out\" ((op i64) (plen i64) (ok i64)) -> () (attrs noguard)\n        (let* ((mask i64 (- 0 ok)) (n8 i64 (and plen -8)) (i i64 0))\n          (while (< i n8)\n            (let ((p ptr (i64->ptr (+ op i))))\n              (store i64 p 0 (and (load i64 p 0) mask)))\n            (set! i (+ i 8)))\n          (while (< i plen)\n            (let ((p ptr (i64->ptr (+ op i))))\n              (store i8 p 0 (trunc i8 (and (zext i64 (load i8 p 0)) mask))))\n            (set! i (+ i 1)))))"
    ),
    sexp(
      "rt_w1d_ccm_run",
      sexp(
        sexp(al_sym("args"), al_sym("ptr")),
        sexp(al_sym("op"), al_sym("i64")),
        sexp(al_sym("is_open"), al_sym("i64"))
      ),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_w1d_ccm_run\" ((args ptr) (op i64) (is_open i64)) -> (i64) (attrs noguard)\n        (let* ((f0 i64 (load-acq i64 (i64->ptr (val->i64 (data \"rt_d_aead_hw_flags\"))) 0))\n               (fl i64 (and (if (!= f0 0) f0 (call \"rt_w1d_aead_hw_flags\")) 2))\n               (kp i64 (load i64 args 0)) (np i64 (load i64 args 8)) (nlen i64 (load i64 args 16))\n               (ap i64 (load i64 args 24)) (alen i64 (load i64 args 32))\n               (pp i64 (load i64 args 40)) (plen i64 (load i64 args 48)) (tlen i64 (load i64 args 56))\n               (lval i64 (- 15 nlen)) (ok i64 1)\n               (st ptr (alloca 48)) (a0 ptr st) (tm ptr (ptr+ st 16)) (s0 ptr (ptr+ st 32)))\n          (store i64 a0 0 0) (store i64 a0 8 0)\n          (store i8 a0 0 (trunc i8 (- lval 1)))\n          (memcpy (ptr+ a0 1) (i64->ptr np) nlen)\n          (impl\n            (x86-64\n              (if (and (!= (and fl 2) 0) (> tlen 0) (<= alen 240))\n                (let* ((hdr ptr (alloca 272)) (ctx ptr (alloca 72))\n                       (bpos i64 (if (> alen 0) (and (+ (+ 18 alen) 15) -16) 16)))\n                  (store i8 hdr 0 (trunc i8 (or (if (> alen 0) 64 0) (or (shl (shr (- tlen 2) 1) 3) (- lval 1)))))\n                  (memcpy (ptr+ hdr 1) (i64->ptr np) nlen)\n                  (let ((k i64 0))\n                    (while (< k lval)\n                      (store i8 hdr (- 15 k) (trunc i8 (and (shr plen (shl k 3)) 255)))\n                      (set! k (+ k 1))))\n                  (if (> alen 0)\n                    (progn\n                      (store i8 hdr 16 (trunc i8 (and (shr alen 8) 255)))\n                      (store i8 hdr 17 (trunc i8 (and alen 255)))\n                      (memcpy (ptr+ hdr 18) (i64->ptr ap) alen)\n                      (let ((pa i64 (- bpos (+ 18 alen))))\n                        (if (> pa 0) (memset (ptr+ hdr (+ 18 alen)) (trunc i8 0) pa)))))\n                  (store i64 ctx 0 kp) (store i64 ctx 8 (ptr->i64 a0)) (store i64 ctx 16 (ptr->i64 hdr))\n                  (store i64 ctx 24 (if (== is_open 0) -1 -2)) (store i64 ctx 32 (shr bpos 4))\n                  (store i64 ctx 40 pp) (store i64 ctx 48 plen) (store i64 ctx 56 op) (store i64 ctx 64 (ptr->i64 tm))\n                  (call \"rt_aead_aes128_cbcmac_hw\" (ptr->i64 ctx))\n                  (if (== is_open 0)\n                    (memcpy (i64->ptr (+ op plen)) tm tlen)\n                    (let ((diff i64 0) (i i64 0))\n                      (if (== tlen 8)\n                        (set! diff (xor (load i64 tm 0) (load i64 (i64->ptr (+ pp plen)) 0)))\n                        (while (< i tlen)\n                          (set! diff (or diff (xor (zext i64 (load i8 tm i))\n                                                   (zext i64 (load i8 (i64->ptr (+ pp (+ plen i))) 0)))))\n                          (set! i (+ i 1))))\n                      (set! ok (select (== diff 0) 1 0))\n                      (call-void \"rt_w1d_ccm_mask_out\" op plen ok)))\n                  (call-void \"rt_w1d_aead_zero_buf\" hdr bpos)\n                  (call-void \"rt_w1d_aead_zero_buf\" st 32)\n                  (ret ok))))\n            (portable (progn)))\n          (if (== tlen 0)\n            (progn\n              (store i8 a0 15 (trunc i8 1))\n              (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) pp plen op fl))\n            (progn\n              (store i64 s0 0 0) (store i64 s0 8 0)\n              (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) (ptr->i64 s0) 16 (ptr->i64 s0) fl)\n              (store i8 a0 15 (trunc i8 1))\n              (if (== is_open 0)\n                (progn\n                  (call-void \"rt_w1d_ccm_mac\" args (ptr->i64 tm) fl)\n                  (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) pp plen op fl)\n                  (let ((i i64 0))\n                    (while (< i tlen)\n                      (store i8 (i64->ptr (+ op (+ plen i))) 0\n                        (trunc i8 (xor (zext i64 (load i8 tm i)) (zext i64 (load i8 s0 i)))))\n                      (set! i (+ i 1)))))\n                (progn\n                  (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) pp plen op fl)\n                  (store i64 args 40 op)\n                  (call-void \"rt_w1d_ccm_mac\" args (ptr->i64 tm) fl)\n                  (let ((diff i64 0) (i i64 0))\n                    (while (< i tlen)\n                      (set! diff (or diff (xor (xor (zext i64 (load i8 tm i)) (zext i64 (load i8 s0 i)))\n                                               (zext i64 (load i8 (i64->ptr (+ pp (+ plen i))) 0)))))\n                      (set! i (+ i 1)))\n                    (set! ok (select (== diff 0) 1 0))\n                    (call-void \"rt_w1d_ccm_mask_out\" op plen ok))))))\n          (call-void \"rt_w1d_aead_zero_buf\" st 48)\n          (if (== (and fl 2) 0) (call-void \"rt_w1d_aes_scrub_stack\"))\n          (ret ok)))"
    ),
    sexp(
      "rt_w1d_ccm_entry",
      sexp(
        sexp(al_sym("is_open"), al_sym("i64")),
        sexp(al_sym("key"), al_sym("val")),
        sexp(al_sym("nonce"), al_sym("val")),
        sexp(al_sym("aad"), al_sym("val")),
        sexp(al_sym("data"), al_sym("val")),
        sexp(al_sym("tlenv"), al_sym("val"))
      ),
      sexp(al_sym("val")),
      nullptr,
      "(routine \"rt_w1d_ccm_entry\" ((is_open i64) (key val) (nonce val) (aad val) (data val) (tlenv val)) -> (val)\n        (let ((wk i64 (val->i64 key)) (wn i64 (val->i64 nonce)) (wa i64 (val->i64 aad))\n              (wd i64 (val->i64 data)) (wt i64 (val->i64 tlenv)))\n          (if (or (!= (and wk 7) 2) (or (!= (and wn 7) 2) (or (!= (and wa 7) 2) (!= (and wd 7) 2))))\n            (tailcall \"rt_w1d_err_not_str_val\"))\n          (if (!= (and wt 7) 0) (tailcall \"rt_w1d_err_not_num_val\"))\n          (let* ((ok i64 (- wk 2)) (on i64 (- wn 2)) (oa i64 (- wa 2)) (od i64 (- wd 2))\n                 (klen i64 (load i64 (i64->ptr ok) 8)) (nlen i64 (load i64 (i64->ptr on) 8))\n                 (alen i64 (load i64 (i64->ptr oa) 8)) (dlen i64 (load i64 (i64->ptr od) 8)) (tlen i64 (sar wt 3)))\n            (if (or (!= klen 16) (< nlen 7) (> nlen 13)\n                    (and (!= tlen 0) (or (< tlen 4) (> tlen 16) (!= (and tlen 1) 0))))\n              (tailcall \"rt_w1d_ccm_bad\"))\n            (if (and (!= is_open 0) (< dlen tlen)) (ret (nil)))\n            (let* ((plen i64 (if (== is_open 0) dlen (- dlen tlen)))\n                   (lval i64 (- 15 nlen))\n                   (out_len i64 (if (== is_open 0) (+ plen tlen) plen)))\n              (if (or (< plen 0) (> plen (- 268435456 tlen))\n                      (and (== lval 2) (>= plen 65536))\n                      (and (== lval 3) (>= plen 16777216)))\n                (tailcall \"rt_w1d_ccm_bad\"))\n              (let* ((totb i64 (and (+ out_len 24) -8)) (hp0 i64 (hp-get)) (lim i64 (hl-get)) (nxt i64 (+ hp0 totb))\n                     (fast i64 (select (or (> out_len 256) (== (tc-load sandbox) 2) (!= (tc-load arena-depth) 0)\n                                           (u< nxt hp0) (u> nxt lim)) 0 1)))\n                (let ((out val (nil)))\n                  (if (!= fast 0)\n                    (progn\n                      (hp-set nxt)\n                      (store i64 (i64->ptr hp0) 0 (or (shl totb 8) 16))\n                      (store i64 (i64->ptr hp0) 8 out_len)\n                      (store i64 (i64->ptr hp0) (- totb 8) 0)\n                      (set! out (i64->val (or hp0 2))))\n                    (progn\n                      (if (== (tc-load sandbox) 2)\n                        (call-void \"rt_w1d_sb_charge\" (+ 3 (shr (+ alen (shl plen 1)) 4))))\n                      (set! out (call \"rt_str_alloc_any\" out_len))))\n                  (let* ((args ptr (alloca 64))\n                         (ok2 i64 (- (val->i64 key) 2)) (on2 i64 (- (val->i64 nonce) 2))\n                         (oa2 i64 (- (val->i64 aad) 2)) (od2 i64 (- (val->i64 data) 2)) (oo i64 (- (val->i64 out) 2)))\n                    (store i64 args 0 (+ ok2 16)) (store i64 args 8 (+ on2 16)) (store i64 args 16 nlen)\n                    (store i64 args 24 (+ oa2 16)) (store i64 args 32 alen)\n                    (store i64 args 40 (+ od2 16)) (store i64 args 48 plen) (store i64 args 56 tlen)\n                    (let ((rc i64 (call \"rt_w1d_ccm_run\" args (+ oo 16) is_open)))\n                      (ret (i64->val (select (== rc 1) (val->i64 out) 7)))))))))))"
    )
  );
}

/// Thin builtin entry wrappers for `bytes-aes128-ccm-star-{seal,open}` forwarding to `rt_w1d_ccm_entry`.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_aes_ccm_entries() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_b_bytes_aes128_ccm_star_seal",
      sexp(
        sexp(al_sym("key"), al_sym("val")),
        sexp(al_sym("nonce"), al_sym("val")),
        sexp(al_sym("aad"), al_sym("val")),
        sexp(al_sym("pt"), al_sym("val")),
        sexp(al_sym("tlen"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("tailcall"),
        "rt_w1d_ccm_entry",
        int64_t{0},
        al_sym("key"),
        al_sym("nonce"),
        al_sym("aad"),
        al_sym("pt"),
        al_sym("tlen")
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_b_bytes_aes128_ccm_star_open",
      sexp(
        sexp(al_sym("key"), al_sym("val")),
        sexp(al_sym("nonce"), al_sym("val")),
        sexp(al_sym("aad"), al_sym("val")),
        sexp(al_sym("ct"), al_sym("val")),
        sexp(al_sym("tlen"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("tailcall"),
        "rt_w1d_ccm_entry",
        int64_t{1},
        al_sym("key"),
        al_sym("nonce"),
        al_sym("aad"),
        al_sym("ct"),
        al_sym("tlen")
      )
    )
  );
}

/// Readable lazy Alien-S v2 specs (part 1): original 4-bit op 16 `rt_w1d_ecc_p256_vmul`, field dispatch `rt_w1d_p256_op`,
/// and dedicated op 27 `rt_w1d_p256_inv` (x86-64 half-delta safegcd or portable 12-mul addition chain).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_ecc_vmul4_inv_specs() {
  return sexp(
    sexp(
      "rt_w1d_ecc_p256_vmul",
      sexp(
        sexp(al_sym("sb"), al_sym("i64")),
        sexp(al_sym("kp"), al_sym("i64")),
        sexp(al_sym("hw"), al_sym("i64"))
      ),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_w1d_ecc_p256_vmul\" ((sb i64) (kp i64) (hw i64)) -> () (attrs noguard)\n        (let* ((k ptr (i64->ptr kp))\n               (k0 i64 (load i64 k 0)) (k1 i64 (load i64 k 8)) (k2 i64 (load i64 k 16))\n               (k3 i64 (load i64 k 24)) (k4 i64 (load i64 k 32))\n               (w0 i64 (or k0 (shl k1 52))) (w1 i64 (or (shr k1 12) (shl k2 40)))\n               (w2 i64 (or (shr k2 24) (shl k3 28))) (w3 i64 (or (shr k3 36) (shl k4 16)))\n               (qt ptr (alloca 512)) (qti i64 (ptr->i64 qt)) (u ptr (alloca 32))\n               (z0 ptr (alloca 32)) (ny ptr (alloca 32))\n               (z0i i64 (ptr->i64 z0)) (nyi i64 (ptr->i64 ny)) (m i64 0))\n          (while (< m 8)\n            (memcpy (ptr+ qt (shl m 6)) (i64->ptr (+ (+ sb 800) (* m 96))) 64)\n            (set! m (+ m 1)))\n          (store i64 u 0 (or (shr w0 1) (shl w1 63)))\n          (store i64 u 8 (or (shr w1 1) (shl w2 63)))\n          (store i64 u 16 (or (shr w2 1) (shl w3 63)))\n          (store i64 u 24 (shr w3 1))\n          (memset z0 (trunc i8 0) 32)\n          (let ((idx63 i64 (and (shr (load i64 u 24) 60) 7)))\n            (if (!= hw 0)\n              (call-void \"rt_ecc_lookup_hw\" sb qti 2 8 idx63)\n              (call-void \"rt_w1d_ecc_lookup\" sb qti 8 8 idx63))\n            (memcpy (i64->ptr (+ sb 64)) (i64->ptr (+ sb 672)) 32))\n          (let ((j i64 62))\n            (while (>= j 1)\n              (let* ((wj i64 (load i64 u (shl (shr j 4) 3)))\n                     (vj i64 (and (shr wj (shl (and j 15) 2)) 15))\n                     (neg i64 (xor (shr vj 3) 1))\n                     (idx i64 (and (xor vj (- 0 neg)) 7)))\n                (if (!= hw 0)\n                  (progn\n                    (call-void \"rt_p256_dbl_hw\" sb 4)\n                    (call-void \"rt_ecc_lookup_hw\" (+ sb 96) qti 2 8 idx)\n                    (call-void \"rt_p256_madd_hw\" sb (+ sb 96) neg (+ sb 320)))\n                  (progn\n                    (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 4)\n                    (call-void \"rt_w1d_ecc_lookup\" (+ sb 96) qti 8 8 idx)\n                    (call-void \"rt_w1d_ecc_p256_madd_sw\" sb (+ sb 96) neg (+ sb 320)))))\n              (set! j (- j 1))))\n          (let* ((v0 i64 (and (load i64 u 0) 15)) (neg0 i64 (xor (shr v0 3) 1))\n                 (idx0 i64 (and (xor v0 (- 0 neg0)) 7)))\n            (if (!= hw 0)\n              (progn\n                (call-void \"rt_p256_dbl_hw\" sb 4)\n                (call-void \"rt_ecc_lookup_hw\" (+ sb 192) qti 2 8 idx0)\n                (call-void \"rt_p256_sub_hw\" nyi z0i (+ sb 224)))\n              (progn\n                (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 4)\n                (call-void \"rt_w1d_ecc_lookup\" (+ sb 192) qti 8 8 idx0)\n                (call-void \"rt_w1d_ecc_sub\" nyi z0i (+ sb 224) 1)))\n            (call-void \"rt_w1d_ecc_cmov\" (+ sb 224) nyi 4 (- 0 neg0))\n            (memcpy (i64->ptr (+ sb 256)) (i64->ptr (+ sb 672)) 32))\n          (call-void \"rt_w1d_aead_zero_buf\" qt 512)\n          (call-void \"rt_w1d_aead_zero_buf\" u 32)\n          (call-void \"rt_w1d_aead_zero_buf\" ny 32)))"
    ),
    sexp(
      "rt_w1d_p256_op",
      sexp(
        sexp(al_sym("k"), al_sym("i64")),
        sexp(al_sym("d"), al_sym("i64")),
        sexp(al_sym("a"), al_sym("i64")),
        sexp(al_sym("b"), al_sym("i64")),
        sexp(al_sym("hw"), al_sym("i64")),
        sexp(al_sym("tp"), al_sym("i64"))
      ),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_w1d_p256_op\" ((k i64) (d i64) (a i64) (b i64) (hw i64) (tp i64)) -> () (attrs noguard)\n        (if (== k 0)\n          (if (!= hw 0) (call-void \"rt_p256_mont_mul_hw\" d a b) (call-void \"rt_w1d_ecc_mul\" d a b 1 tp))\n          (if (== k 1)\n            (if (!= hw 0) (call-void \"rt_p256_mont_sq_hw\" d a b) (call-void \"rt_w1d_ecc_sqr\" d a b 1 tp))\n            (if (== k 2)\n              (if (!= hw 0) (call-void \"rt_p256_add_hw\" d a b) (call-void \"rt_w1d_ecc_add\" d a b 1))\n              (if (!= hw 0) (call-void \"rt_p256_sub_hw\" d a b) (call-void \"rt_w1d_ecc_sub\" d a b 1))))))"
    ),
    sexp(
      "rt_w1d_p256_inv",
      sexp(
        sexp(al_sym("dp"), al_sym("i64")),
        sexp(al_sym("ap"), al_sym("i64")),
        sexp(al_sym("hw"), al_sym("i64")),
        sexp(al_sym("tp"), al_sym("i64"))
      ),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_w1d_p256_inv\" ((dp i64) (ap i64) (hw i64) (tp i64)) -> () (attrs noguard)\n        (if (!= hw 0) (progn (call-void \"rt_p256_mont_sq_hw\" dp ap 0) (ret)))\n        (let* ((t ptr (alloca 192))\n               (i0 i64 (ptr->i64 t)) (i1 i64 (+ i0 32)) (i2 i64 (+ i0 64))\n               (i3 i64 (+ i0 96)) (i4 i64 (+ i0 128)) (ai i64 (+ i0 160)))\n          (memcpy (i64->ptr ai) (i64->ptr ap) 32)\n          (call-void \"rt_w1d_ecc_sqr\" i0 ai 1 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 ai 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i1 i0 1 1 tp) (call-void \"rt_w1d_ecc_mul\" i1 i1 ai 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i2 i1 3 1 tp) (call-void \"rt_w1d_ecc_mul\" i2 i2 i1 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i3 i2 6 1 tp) (call-void \"rt_w1d_ecc_mul\" i3 i3 i2 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i2 i3 3 1 tp) (call-void \"rt_w1d_ecc_mul\" i2 i2 i1 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i3 i2 15 1 tp) (call-void \"rt_w1d_ecc_mul\" i3 i3 i2 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i4 i3 2 1 tp) (call-void \"rt_w1d_ecc_mul\" i4 i4 i0 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i4 32 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 ai 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 128 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 i4 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 32 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 i4 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 30 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 i3 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 2 1 tp) (call-void \"rt_w1d_ecc_mul\" i1 i0 ai 1 tp)\n          (memcpy (i64->ptr dp) (i64->ptr i1) 32)\n          (call-void \"rt_w1d_aead_zero_buf\" t 192)))"
    ),
    sexp(
      "rt_w1d_ecc_x25519_ladder",
      sexp(
        sexp(al_sym("sb"), al_sym("i64")),
        sexp(al_sym("kp"), al_sym("i64")),
        sexp(al_sym("hw"), al_sym("i64")),
        sexp(al_sym("tp"), al_sym("i64"))
      ),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_w1d_ecc_x25519_ladder\" ((sb i64) (kp i64) (hw i64) (tp i64)) -> () (attrs noguard)\n        (let* ((k ptr (alloca 32)) (ki i64 (ptr->i64 k)) (kp0 ptr (i64->ptr kp)) (swap i64 0) (i i64 254))\n          (store i64 k 0  (or (and (load i64 kp0 0) 4294967295) (shl (load i64 kp0 8) 32)))\n          (store i64 k 8  (or (and (load i64 kp0 16) 4294967295) (shl (load i64 kp0 24) 32)))\n          (store i64 k 16 (or (and (load i64 kp0 32) 4294967295) (shl (load i64 kp0 40) 32)))\n          (store i64 k 24 (or (and (load i64 kp0 48) 4294967295) (shl (load i64 kp0 56) 32)))\n          (while (>= i 0)\n            (let* ((w i64 (load i64 (i64->ptr ki) (shl (shr i 6) 3)))\n                   (bit i64 (and (shr w (and i 63)) 1))\n                   (sw i64 (xor swap bit)))\n              (set! swap bit)\n              (call-void \"rt_w1d_ecc_cswap\" (+ sb 32) (+ sb 96) 8 (- 0 sw))\n              (if (!= hw 0)\n                (progn\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 160) (+ sb 32) (+ sb 64))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 224) (+ sb 32) (+ sb 64))\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 320) (+ sb 96) (+ sb 128))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 352) (+ sb 96) (+ sb 128))\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 192) (+ sb 160) 1)\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 256) (+ sb 224) 1)\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 384) (+ sb 352) (+ sb 160))\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 416) (+ sb 320) (+ sb 224))\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 96) (+ sb 384) (+ sb 416))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 128) (+ sb 384) (+ sb 416))\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 96) (+ sb 96) 1)\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 128) (+ sb 128) 1)\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 128) (+ sb 128) sb)\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 32) (+ sb 192) (+ sb 256))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 288) (+ sb 192) (+ sb 256))\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 160) (+ sb 288) (+ sb 448))\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 160) (+ sb 160) (+ sb 192))\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 64) (+ sb 288) (+ sb 160)))\n                (progn\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 160) (+ sb 32) (+ sb 64) 0)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 224) (+ sb 32) (+ sb 64) 0)\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 320) (+ sb 96) (+ sb 128) 0)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 352) (+ sb 96) (+ sb 128) 0)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 192) (+ sb 160) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 256) (+ sb 224) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 384) (+ sb 352) (+ sb 160) 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 416) (+ sb 320) (+ sb 224) 0 tp)\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 96) (+ sb 384) (+ sb 416) 0)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 128) (+ sb 384) (+ sb 416) 0)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 96) (+ sb 96) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 128) (+ sb 128) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 128) (+ sb 128) sb 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 32) (+ sb 192) (+ sb 256) 0 tp)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 288) (+ sb 192) (+ sb 256) 0)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 160) (+ sb 288) (+ sb 448) 0 tp)\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 160) (+ sb 160) (+ sb 192) 0)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 64) (+ sb 288) (+ sb 160) 0 tp))))\n            (set! i (- i 1)))\n          (call-void \"rt_w1d_ecc_cswap\" (+ sb 32) (+ sb 96) 8 (- 0 swap))\n          (call-void \"rt_w1d_aead_zero_buf\" (i64->ptr ki) 32)))"
    )
  );
}

/// Readable lazy Alien-S v2 specs (part 2): dedicated op 26 `rt_w1d_ecc_p256_vmul5` (5-bit 16-entry affine multiply).
// local
[[nodiscard]] AlVal xa_air_rt_w1d_ecc_vmul5_specs() {
  return sexp(
    sexp(
      "rt_w1d_ecc_p256_vmul5",
      sexp(
        sexp(al_sym("sb"), al_sym("i64")),
        sexp(al_sym("kp"), al_sym("i64")),
        sexp(al_sym("hw"), al_sym("i64"))
      ),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      "(routine \"rt_w1d_ecc_p256_vmul5\" ((sb i64) (kp i64) (hw i64)) -> () (attrs noguard)\n        (let* ((buf ptr (alloca 2144))\n               (qti i64 (ptr->i64 buf)) (hsi i64 (+ qti 1024)) (sci i64 (+ qti 1504))\n               (p0x i64 sci) (p0y i64 (+ sci 32)) (p2x i64 (+ sci 64)) (p2y i64 (+ sci 96))\n               (zacc i64 (+ sci 128)) (zinv i64 (+ sci 160))\n               (t0 i64 (+ sci 192)) (t1 i64 (+ sci 224)) (t2 i64 (+ sci 256))\n               (t3 i64 (+ sci 288)) (t4 i64 (+ sci 320)) (t5 i64 (+ sci 352))\n               (tp i64 (+ sci 384)) (ui i64 (+ sci 448)) (z0i i64 (+ sci 480))\n               (nyi i64 (+ sci 512)) (qpi i64 (+ sci 544)) (stp i64 (+ sci 608))\n               (c1 i64 (+ sb 672)) (qx0 i64 (+ sb 800)) (qy0 i64 (+ sb 832)) (i i64 1))\n          (memcpy buf (i64->ptr qx0) 64)\n          (call-void \"rt_w1d_p256_op\" 2 zacc qy0 qy0 hw tp)\n          (call-void \"rt_w1d_p256_op\" 1 t0 qy0 1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 0 t1 qx0 t0 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t1 t1 t1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 p0x t1 t1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 t2 qx0 c1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 qx0 c1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 0 t2 t2 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 t2 t2 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t2 t3 t2 hw tp)\n          (call-void \"rt_w1d_p256_op\" 1 t3 t2 1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t4 p0x p0x hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 p2x t3 t4 hw tp)\n          (call-void \"rt_w1d_p256_op\" 1 t3 t0 1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 t3 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 t3 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 p0y t3 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 t3 p0x p2x hw tp)\n          (call-void \"rt_w1d_p256_op\" 0 t3 t2 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 p2y t3 p0y hw tp)\n          (while (< i 16)\n            (let* ((px i64 (if (== i 1) p0x (+ qti (shl (- i 1) 6)))) (py i64 (+ px 32))\n                   (qi i64 (+ qti (shl i 6))) (qyi i64 (+ qi 32)) (hi i64 (+ hsi (shl (- i 1) 5))))\n              (call-void \"rt_w1d_p256_op\" 3 hi p2x px hw tp)\n              (call-void \"rt_w1d_p256_op\" 1 t0 hi 1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t1 px t0 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 p2x p2x t0 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t2 p2x t1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t4 p2y py hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t3 py t2 hw tp)\n              (if (< i 15) (call-void \"rt_w1d_p256_op\" 0 p2y p2y t2 hw tp))\n              (call-void \"rt_w1d_p256_op\" 1 t5 t4 1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t5 t5 t1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 qi t5 p2x hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t5 t1 qi hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t5 t4 t5 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 qyi t5 t3 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 zacc zacc hi hw tp))\n            (set! i (+ i 1)))\n          (call-void \"rt_w1d_p256_inv\" zinv zacc hw tp)\n          (set! i 15)\n          (while (>= i 1)\n            (let* ((qi i64 (+ qti (shl i 6))) (qyi i64 (+ qi 32)))\n              (call-void \"rt_w1d_p256_op\" 1 t0 zinv 1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t1 t0 zinv hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 qi qi t0 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 qyi qyi t1 hw tp)\n              (if (> i 1) (call-void \"rt_w1d_p256_op\" 0 zinv zinv (+ hsi (shl (- i 1) 5)) hw tp)))\n            (set! i (- i 1)))\n          (let* ((k ptr (i64->ptr kp)) (u ptr (i64->ptr ui))\n                 (k0 i64 (load i64 k 0)) (k1 i64 (load i64 k 8)) (k2 i64 (load i64 k 16))\n                 (k3 i64 (load i64 k 24)) (k4 i64 (load i64 k 32))\n                 (w0 i64 (or k0 (shl k1 52))) (w1 i64 (or (shr k1 12) (shl k2 40)))\n                 (w2 i64 (or (shr k2 24) (shl k3 28))) (w3 i64 (or (shr k3 36) (shl k4 16))))\n            (store i64 u 0 (or (shr w0 1) (shl w1 63)))\n            (store i64 u 8 (or (shr w1 1) (shl w2 63)))\n            (store i64 u 16 (or (shr w2 1) (shl w3 63)))\n            (store i64 u 24 (shr w3 1))\n            (memset (i64->ptr z0i) (trunc i8 0) 32)\n            (memcpy (i64->ptr sb) buf 64)\n            (memcpy (i64->ptr (+ sb 64)) (i64->ptr c1) 32)\n            (let ((j i64 50))\n              (while (>= j 1)\n                (let* ((bit i64 (* j 5)) (wi i64 (shr bit 6)) (bo i64 (and bit 63))\n                       (lo i64 (load i64 u (shl wi 3)))\n                       (vj i64 (and (if (<= bo 59)\n                                      (shr lo bo)\n                                      (or (shr lo bo) (shl (load i64 u (shl (+ wi 1) 3)) (- 64 bo))))\n                                    31))\n                       (neg i64 (xor (shr vj 4) 1))\n                       (idx i64 (and (xor vj (- 0 neg)) 15)))\n                  (if (!= hw 0)\n                    (progn\n                      (call-void \"rt_p256_dbl_hw\" sb 5)\n                      (call-void \"rt_ecc_lookup_hw\" qpi qti 2 16 idx)\n                      (call-void \"rt_p256_madd_hw\" sb qpi neg stp))\n                    (progn\n                      (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 5)\n                      (call-void \"rt_w1d_ecc_lookup\" qpi qti 8 16 idx)\n                      (call-void \"rt_w1d_ecc_p256_madd_sw\" sb qpi neg stp))))\n                (set! j (- j 1))))\n            (let* ((v0 i64 (and (load i64 u 0) 31)) (neg0 i64 (xor (shr v0 4) 1))\n                   (idx0 i64 (and (xor v0 (- 0 neg0)) 15)))\n              (if (!= hw 0)\n                (progn\n                  (call-void \"rt_p256_dbl_hw\" sb 5)\n                  (call-void \"rt_ecc_lookup_hw\" (+ sb 192) qti 2 16 idx0)\n                  (call-void \"rt_p256_sub_hw\" nyi z0i (+ sb 224)))\n                (progn\n                  (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 5)\n                  (call-void \"rt_w1d_ecc_lookup\" (+ sb 192) qti 8 16 idx0)\n                  (call-void \"rt_w1d_ecc_sub\" nyi z0i (+ sb 224) 1)))\n              (call-void \"rt_w1d_ecc_cmov\" (+ sb 224) nyi 4 (- 0 neg0))\n              (memcpy (i64->ptr (+ sb 256)) (i64->ptr c1) 32)))\n          (call-void \"rt_w1d_aead_zero_buf\" buf 2144)))"
    )
  );
}

/// Target stubs for the AES ECB/CBC-MAC/CTR, fast cache-HIT GCM, and SIMD ChaCha20 leaves (`a64-p` selects `a64-aead-hw`).
[[nodiscard]] AlVal xa_air_rt_w1d_aes_blk_stubs(auto a64_p) {
  if (al_truthy(a64_p)) {
    return sexp(
      sexp(
        al_sym("routine"),
        "rt_aead_aes_ecb_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(
          al_sym("attrs"),
          al_sym("noguard"),
          al_sym("no-tc"),
          al_sym("noinline"),
          al_sym("a64-aead-hw")
        ),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("routine"),
        "rt_aead_aes256_ecb_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(
          al_sym("attrs"),
          al_sym("noguard"),
          al_sym("no-tc"),
          al_sym("noinline"),
          al_sym("a64-aead-hw")
        ),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("routine"),
        "rt_aead_aes128_gcm_fast_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("routine"),
        "rt_aead_aes256_gcm_fast_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("routine"),
        "rt_aead_aes128_cbcmac_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(
          al_sym("attrs"),
          al_sym("noguard"),
          al_sym("no-tc"),
          al_sym("noinline"),
          al_sym("a64-aead-hw")
        ),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("routine"),
        "rt_aead_aes128_ctr_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(
          al_sym("attrs"),
          al_sym("noguard"),
          al_sym("no-tc"),
          al_sym("noinline"),
          al_sym("a64-aead-hw")
        ),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("routine"),
        "rt_aead_chacha20_block_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(
          al_sym("attrs"),
          al_sym("noguard"),
          al_sym("no-tc"),
          al_sym("noinline"),
          al_sym("a64-aead-hw")
        ),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("routine"),
        "rt_aead_chacha20_xor_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(
          al_sym("attrs"),
          al_sym("noguard"),
          al_sym("no-tc"),
          al_sym("noinline"),
          al_sym("a64-aead-hw")
        ),
        sexp(al_sym("ret"), int64_t{0})
      )
    );
  } else {
    return sexp(
      sexp(
        al_sym("routine"),
        "rt_aead_aes_ecb_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("routine"),
        "rt_aead_aes256_ecb_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("routine"),
        "rt_aead_aes128_gcm_fast_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("routine"),
        "rt_aead_aes256_gcm_fast_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("routine"),
        "rt_aead_aes128_cbcmac_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("routine"),
        "rt_aead_aes128_ctr_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("routine"),
        "rt_aead_chacha20_block_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("routine"),
        "rt_aead_chacha20_xor_hw",
        sexp(sexp(al_sym("ctx"), al_sym("i64"))),
        al_sym("->"),
        sexp(al_sym("i64")),
        sexp(al_sym("attrs"), al_sym("noguard"), al_sym("no-tc")),
        sexp(al_sym("ret"), int64_t{0})
      )
    );
  }
}

/// Unexpanded compact SHA-1, HMAC-SHA1, and AES block-mode routine list.
// local
[[nodiscard]] AlVal xa_air_rt_w1d_sha1_raw() {
  return al_cons(xa_air_rt_w1d_sha1_compress_routine(), xa_append_fast(
    xa_air_rt_w1d_sha1_hash_routines(),
    xa_append_fast(
      xa_air_rt_w1d_hmac_sha1_routines(),
      xa_append_fast(
        xa_air_rt_w1d_aes_blk_sw(),
        xa_append_fast(xa_air_rt_w1d_aes_mode_builtins(), xa_air_rt_w1d_aes_ccm_entries())
      )
    )
  ));
}

/// Complete SHA-1, HMAC-SHA1, AES block-mode/CCM*, and P-256 ECC routine list merged into `xa-air-rt-w1d-routines` (eagerly expanded).
[[nodiscard]] AlVal xa_air_rt_w1d_sha1_routines() {
  return xa_append_fast(
    xa_air_rt_w1n_expand_list(
      xa_air_rt_w1d_sha1_raw(),
      nullptr,
      xa_air_rt_w1n_stmpl(),
      nullptr
    ),
    xa_append_fast(
      xa_air_rt_w1d_parse_one_loop(xa_air_rt_w1d_aes_ccm_core_specs(), nullptr),
      xa_append_fast(
        xa_air_rt_w1d_parse_one_loop(xa_air_rt_w1d_aes_ccm_run_specs(), nullptr),
        xa_append_fast(
          xa_air_rt_w1d_parse_one_loop(xa_air_rt_w1d_ecc_vmul4_inv_specs(), nullptr),
          xa_air_rt_w1d_parse_one_loop(xa_air_rt_w1d_ecc_vmul5_specs(), nullptr)
        )
      )
    )
  );
}

/// Lazy SHA-1, HMAC-SHA1, AES block-mode/CCM*, and P-256 ECC routine list merged into `xa-air-rt-w1d-routines-lazy` (expanded on demand).
[[nodiscard]] AlVal xa_air_rt_w1d_sha1_routines_lazy() {
  return xa_append_fast(
    xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_sha1_raw(), al_sym("w2p"), nullptr, nullptr),
    xa_append_fast(
      xa_air_rt_w1d_parse_one_lazy_loop(xa_air_rt_w1d_aes_ccm_core_specs(), nullptr),
      xa_append_fast(
        xa_air_rt_w1d_parse_one_lazy_loop(xa_air_rt_w1d_aes_ccm_run_specs(), nullptr),
        xa_append_fast(
          xa_air_rt_w1d_parse_one_lazy_loop(xa_air_rt_w1d_ecc_vmul4_inv_specs(), nullptr),
          xa_air_rt_w1d_parse_one_lazy_loop(xa_air_rt_w1d_ecc_vmul5_specs(), nullptr)
        )
      )
    )
  );
}


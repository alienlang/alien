// [Alien pure view (cpp) | 12 fns, 0 structs | 0 effectful]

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

/// Return static AIR (data ...) forms for supervision exit symbols and error diagnostics.
[[nodiscard]] AlVal xa_acr_links_data_forms() {
  return sexp(
    sexp(al_sym("data"), "acr_d_sym_exit", "string", "exit"),
    sexp(al_sym("data"), "acr_d_sym_kill", "string", "kill"),
    sexp(
      al_sym("data"),
      "acr_d_msg_noproc",
      "string",
      "link: target process does not exist\n"
    ),
    sexp(al_sym("data"), "acr_d_msg_killed", "string", "actor exited by signal\n")
  );
}

/// Collect the locked link-list operations that manage peer pins and in-flight nodes.
// local
[[nodiscard]] AlVal xa_acr_links_link_nodes() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_otp_link_has_locked",
      sexp(sexp(al_sym("act"), al_sym("i64")), sexp(al_sym("peer"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("cur"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("act")),
              int64_t{176}
            )
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0}),
              al_sym("peer")
            ),
            sexp(al_sym("ret"), int64_t{1})
          ),
          sexp(
            al_sym("set!"),
            al_sym("cur"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{8})
          )
        ),
        sexp(al_sym("ret"), int64_t{0})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_otp_link_remove_locked",
      sexp(sexp(al_sym("act"), al_sym("i64")), sexp(al_sym("peer"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("cur"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("act")),
              int64_t{176}
            )
          ),
          sexp(al_sym("prev"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("nxt"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{8})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("=="),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0}),
                al_sym("peer")
              ),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("prev"), int64_t{0}),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("act")),
                    int64_t{176},
                    al_sym("nxt")
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("prev")),
                    int64_t{8},
                    al_sym("nxt")
                  )
                ),
                sexp(al_sym("call-void"), "rt_w2p_mon_free", al_sym("cur")),
                sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("peer")),
                sexp(al_sym("ret"), int64_t{1})
              )
            ),
            sexp(al_sym("set!"), al_sym("prev"), al_sym("cur")),
            sexp(al_sym("set!"), al_sym("cur"), al_sym("nxt"))
          )
        ),
        sexp(al_sym("ret"), int64_t{0})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_otp_link_remove_lid_locked",
      sexp(sexp(al_sym("act"), al_sym("i64")), sexp(al_sym("lid"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("cur"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("act")),
              int64_t{176}
            )
          ),
          sexp(al_sym("prev"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("nxt"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{8})
              ),
              sexp(
                al_sym("praw"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0})
              ),
              sexp(al_sym("peer"), al_sym("i64"), sexp(al_sym("and"), al_sym("praw"), int64_t{-2}))
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("!="), al_sym("peer"), int64_t{0}),
                sexp(
                  al_sym("=="),
                  sexp(
                    al_sym("and"),
                    sexp(
                      al_sym("load"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("peer")),
                      int64_t{0}
                    ),
                    int64_t{4294967295LL}
                  ),
                  al_sym("lid")
                )
              ),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), sexp(al_sym("and"), al_sym("praw"), int64_t{1}), int64_t{0}),
                  sexp(al_sym("ret"), int64_t{2})
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("prev"), int64_t{0}),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("act")),
                    int64_t{176},
                    al_sym("nxt")
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("prev")),
                    int64_t{8},
                    al_sym("nxt")
                  )
                ),
                sexp(al_sym("call-void"), "rt_w2p_mon_free", al_sym("cur")),
                sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("peer")),
                sexp(al_sym("ret"), int64_t{1})
              )
            ),
            sexp(al_sym("set!"), al_sym("prev"), al_sym("cur")),
            sexp(al_sym("set!"), al_sym("cur"), al_sym("nxt"))
          )
        ),
        sexp(al_sym("ret"), int64_t{0})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_otp_link_mark_locked",
      sexp(sexp(al_sym("act"), al_sym("i64")), sexp(al_sym("peer"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("cur"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("act")),
              int64_t{176}
            )
          )
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("=="),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0}),
              al_sym("peer")
            ),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("cur")),
                int64_t{0},
                sexp(al_sym("or"), al_sym("peer"), int64_t{1})
              ),
              sexp(al_sym("ret"), int64_t{1})
            )
          ),
          sexp(
            al_sym("set!"),
            al_sym("cur"),
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{8})
          )
        ),
        sexp(al_sym("ret"), int64_t{0})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_otp_link_unmark_locked",
      sexp(sexp(al_sym("act"), al_sym("i64")), sexp(al_sym("peer"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("cur"),
            al_sym("i64"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("act")),
              int64_t{176}
            )
          ),
          sexp(al_sym("prev"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("tag"), al_sym("i64"), sexp(al_sym("or"), al_sym("peer"), int64_t{1}))
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("nxt"),
                al_sym("i64"),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{8})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("=="),
                sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0}),
                al_sym("tag")
              ),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("prev"), int64_t{0}),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("act")),
                    int64_t{176},
                    al_sym("nxt")
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("prev")),
                    int64_t{8},
                    al_sym("nxt")
                  )
                ),
                sexp(al_sym("call-void"), "rt_w2p_mon_free", al_sym("cur")),
                sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("peer")),
                sexp(al_sym("ret"), int64_t{1})
              )
            ),
            sexp(al_sym("set!"), al_sym("prev"), al_sym("cur")),
            sexp(al_sym("set!"), al_sym("cur"), al_sym("nxt"))
          )
        ),
        sexp(al_sym("ret"), int64_t{0})
      )
    )
  );
}

/// Collect helpers to force a local exit or deliver a detached exit message.
// local
[[nodiscard]] AlVal xa_acr_links_exit_delivery() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_otp_force_exit",
      sexp(sexp(al_sym("target"), al_sym("i64"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("widx"),
            al_sym("i64"),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("target")),
              int64_t{8}
            )
          )
        ),
        sexp(al_sym("if"), sexp(al_sym("<"), al_sym("widx"), int64_t{0}), sexp(al_sym("ret"))),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("warr"),
              al_sym("i64"),
              sexp(
                al_sym("load-acq"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_workers_ptr")),
                int64_t{0}
              )
            )
          ),
          sexp(al_sym("if"), sexp(al_sym("=="), al_sym("warr"), int64_t{0}), sexp(al_sym("ret"))),
          sexp(
            al_sym("let"),
            sexp(
              sexp(al_sym("mlk"), al_sym("i64"), sexp(al_sym("+"), al_sym("target"), int64_t{64})),
              sexp(al_sym("w"), al_sym("i64"), int64_t{0}),
              sexp(al_sym("need_wake"), al_sym("i64"), int64_t{0}),
              sexp(al_sym("pushed"), al_sym("i64"), int64_t{0}),
              sexp(al_sym("marked"), al_sym("i64"), int64_t{0})
            ),
            sexp(al_sym("call-void"), "rt_spin_lock", al_sym("mlk")),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("load-acq"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("target")),
                  int64_t{88}
                ),
                int64_t{0}
              ),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("store-rel"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("target")),
                  int64_t{192},
                  int64_t{2}
                ),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("tc"),
                      al_sym("i64"),
                      sexp(
                        al_sym("load-acq"),
                        al_sym("i64"),
                        sexp(al_sym("i64->ptr"), al_sym("target")),
                        int64_t{32}
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("!="), al_sym("tc"), int64_t{0}),
                    sexp(
                      al_sym("let"),
                      sexp(
                        sexp(
                          al_sym("job"),
                          al_sym("i64"),
                          sexp(
                            al_sym("load-acq"),
                            al_sym("i64"),
                            sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{122984})),
                            int64_t{0}
                          )
                        )
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("!="), al_sym("job"), int64_t{0}),
                        sexp(
                          al_sym("let"),
                          sexp(
                            sexp(
                              al_sym("child_pid"),
                              al_sym("i64"),
                              sexp(
                                al_sym("load-acq"),
                                al_sym("i64"),
                                sexp(al_sym("i64->ptr"), al_sym("job")),
                                int64_t{120}
                              )
                            )
                          ),
                          sexp(
                            al_sym("if"),
                            sexp(al_sym(">"), al_sym("child_pid"), int64_t{1}),
                            sexp(al_sym("sys-void"), al_sym("kill"), al_sym("child_pid"), int64_t{9})
                          )
                        )
                      )
                    )
                  )
                ),
                sexp(al_sym("set!"), al_sym("marked"), int64_t{1}),
                sexp(
                  al_sym("set!"),
                  al_sym("widx"),
                  sexp(
                    al_sym("load-acq"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("target")),
                    int64_t{8}
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym(">="), al_sym("widx"), int64_t{0}),
                  sexp(
                    al_sym("while"),
                    sexp(al_sym("=="), int64_t{1}, int64_t{1}),
                    sexp(
                      al_sym("set!"),
                      al_sym("w"),
                      sexp(al_sym("+"), al_sym("warr"), sexp(al_sym("*"), al_sym("widx"), int64_t{192}))
                    ),
                    sexp(al_sym("call-void"), "rt_spin_lock", al_sym("w")),
                    sexp(
                      al_sym("let"),
                      sexp(
                        sexp(
                          al_sym("widx2"),
                          al_sym("i64"),
                          sexp(
                            al_sym("load-acq"),
                            al_sym("i64"),
                            sexp(al_sym("i64->ptr"), al_sym("target")),
                            int64_t{8}
                          )
                        )
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("=="), al_sym("widx2"), al_sym("widx")),
                        sexp(
                          al_sym("progn"),
                          sexp(
                            al_sym("if"),
                            sexp(
                              al_sym("=="),
                              sexp(
                                al_sym("load"),
                                al_sym("i64"),
                                sexp(al_sym("i64->ptr"), al_sym("target")),
                                int64_t{16}
                              ),
                              int64_t{4}
                            ),
                            sexp(
                              al_sym("let-mv"),
                              sexp(sexp(al_sym("_old_fe"), al_sym("i64")), sexp(al_sym("fe_ok"), al_sym("b1"))),
                              sexp(
                                al_sym("cas"),
                                al_sym("i64"),
                                sexp(al_sym("i64->ptr"), al_sym("target")),
                                int64_t{16},
                                int64_t{4},
                                int64_t{0}
                              ),
                              sexp(
                                al_sym("if"),
                                al_sym("fe_ok"),
                                sexp(
                                  al_sym("progn"),
                                  sexp(al_sym("call-void"), "rt_acr_timer_remove_locked", al_sym("w"), al_sym("target")),
                                  sexp(
                                    al_sym("store"),
                                    al_sym("i64"),
                                    sexp(al_sym("i64->ptr"), al_sym("target")),
                                    int64_t{128},
                                    int64_t{0}
                                  ),
                                  sexp(al_sym("call-void"), "rt_acr_runq_push_locked", al_sym("w"), al_sym("target")),
                                  sexp(al_sym("set!"), al_sym("pushed"), int64_t{1}),
                                  sexp(
                                    al_sym("set!"),
                                    al_sym("need_wake"),
                                    sexp(al_sym("call"), "rt_acr_claim_worker_wake_ex", al_sym("w"))
                                  )
                                )
                              )
                            )
                          ),
                          sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("w")),
                          sexp(al_sym("break"))
                        ),
                        sexp(
                          al_sym("progn"),
                          sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("w")),
                          sexp(al_sym("set!"), al_sym("widx"), al_sym("widx2")),
                          sexp(al_sym("if"), sexp(al_sym("<"), al_sym("widx"), int64_t{0}), sexp(al_sym("break")))
                        )
                      )
                    )
                  )
                )
              )
            ),
            sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("mlk")),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("need_wake"), int64_t{0}),
              sexp(al_sym("call-void"), "rt_acr_signal_worker", al_sym("w"), al_sym("need_wake")),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("pushed"), int64_t{0}),
                sexp(al_sym("call-void"), "rt_acr_wake_sleeping_peer", al_sym("w"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("marked"), int64_t{0}),
              sexp(al_sym("call-void"), "rt_acr_reactor_cancel_actor", al_sym("target"))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_otp_deliver_exit_sym",
      sexp(
        sexp(al_sym("dst_act"), al_sym("i64")),
        sexp(al_sym("raw_pid"), al_sym("i64")),
        sexp(al_sym("kind"), al_sym("i64"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("enc"), al_sym("i64"), sexp(al_sym("call"), "rt_w2p_msg_alloc", int64_t{0}))),
        sexp(al_sym("if"), sexp(al_sym("=="), al_sym("enc"), int64_t{0}), sexp(al_sym("ret"))),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("p"),
              al_sym("ptr"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("enc"), int64_t{24}))
            ),
            sexp(al_sym("plen"), al_sym("i64"), int64_t{33})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{0},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{5})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{1},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{4})
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("p"),
            int64_t{2},
            sexp(al_sym("trunc"), al_sym("i32"), int64_t{4})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{6},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{101})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{7},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{120})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{8},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{105})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{9},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{116})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{10},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{5})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{11},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{8})
          ),
          sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{12}, al_sym("raw_pid")),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{20},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{5})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{21},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{4})
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("kind"), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("store"),
                al_sym("i32"),
                al_sym("p"),
                int64_t{22},
                sexp(al_sym("trunc"), al_sym("i32"), int64_t{6})
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("p"),
                int64_t{26},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{110})
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("p"),
                int64_t{27},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{111})
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("p"),
                int64_t{28},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{114})
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("p"),
                int64_t{29},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{109})
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("p"),
                int64_t{30},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{97})
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("p"),
                int64_t{31},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{108})
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("p"),
                int64_t{32},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{0})
              ),
              sexp(al_sym("set!"), al_sym("plen"), int64_t{33})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("kind"), int64_t{3}),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("store"),
                  al_sym("i32"),
                  al_sym("p"),
                  int64_t{22},
                  sexp(al_sym("trunc"), al_sym("i32"), int64_t{6})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{26},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{110})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{27},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{111})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{28},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{112})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{29},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{114})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{30},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{111})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{31},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{99})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{32},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{0})
                ),
                sexp(al_sym("set!"), al_sym("plen"), int64_t{33})
              ),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("store"),
                  al_sym("i32"),
                  al_sym("p"),
                  int64_t{22},
                  sexp(al_sym("trunc"), al_sym("i32"), int64_t{5})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{26},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{101})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{27},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{114})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{28},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{114})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{29},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{111})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{30},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{114})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{31},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{0})
                ),
                sexp(al_sym("set!"), al_sym("plen"), int64_t{32})
              )
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("enc")),
            int64_t{16},
            al_sym("plen")
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("<="),
              sexp(al_sym("call"), "rt_acr_deliver_msg", al_sym("dst_act"), al_sym("enc"), int64_t{0}),
              int64_t{0}
            ),
            sexp(al_sym("call-void"), "rt_w2p_msg_free", al_sym("enc"))
          )
        )
      )
    )
  );
}

/// Collect local link, unlink, liveness and trap-exit entry points.
// local
[[nodiscard]] AlVal xa_acr_links_link_api() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_link",
      sexp(sexp(al_sym("target_pid_val"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{32}),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wp"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("target_pid_val")))),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wp"), int64_t{7}), int64_t{5}),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wp"), int64_t{5})),
                  int64_t{0}
                ),
                int64_t{248}
              ),
              int64_t{72}
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_msg_not_pid")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(al_sym("call-void"), "rt_w2p_enter_multicore"),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("self_act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
            sexp(
              al_sym("raw_pid"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("target_pid_val")), int64_t{5})
                ),
                int64_t{8}
              )
            ),
            sexp(
              al_sym("dst_node"),
              al_sym("i64"),
              sexp(al_sym("shr"), al_sym("raw_pid"), int64_t{32})
            ),
            sexp(
              al_sym("dst_local"),
              al_sym("i64"),
              sexp(al_sym("and"), al_sym("raw_pid"), int64_t{4294967295LL})
            ),
            sexp(
              al_sym("my_node"),
              al_sym("i64"),
              sexp(
                al_sym("load-acq"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_node_id")),
                int64_t{0}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("dst_node"), al_sym("my_node")),
              sexp(al_sym("=="), al_sym("dst_node"), int64_t{0})
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("target"),
                  al_sym("i64"),
                  sexp(al_sym("call"), "rt_acr_tbl_lookup", al_sym("dst_local"))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("target"), al_sym("self_act")),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("target")),
                  sexp(al_sym("ret"), sexp(al_sym("true")))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("target"), int64_t{0}),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(al_sym("n1"), al_sym("i64"), sexp(al_sym("call"), "rt_w2p_mon_alloc")),
                    sexp(al_sym("n2"), al_sym("i64"), sexp(al_sym("call"), "rt_w2p_mon_alloc"))
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("or"),
                      sexp(al_sym("=="), al_sym("n1"), int64_t{0}),
                      sexp(al_sym("=="), al_sym("n2"), int64_t{0})
                    ),
                    sexp(
                      al_sym("progn"),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("!="), al_sym("n1"), int64_t{0}),
                        sexp(al_sym("call-void"), "rt_w2p_mon_free", al_sym("n1"))
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("!="), al_sym("n2"), int64_t{0}),
                        sexp(al_sym("call-void"), "rt_w2p_mon_free", al_sym("n2"))
                      ),
                      sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("target")),
                      sexp(al_sym("call-void"), "rt_gc_oom"),
                      sexp(al_sym("ret"), sexp(nullptr))
                    )
                  ),
                  sexp(
                    al_sym("let*"),
                    sexp(
                      sexp(
                        al_sym("lo"),
                        al_sym("i64"),
                        sexp(
                          al_sym("if"),
                          sexp(al_sym("u<"), al_sym("self_act"), al_sym("target")),
                          al_sym("self_act"),
                          al_sym("target")
                        )
                      ),
                      sexp(
                        al_sym("hi"),
                        al_sym("i64"),
                        sexp(
                          al_sym("if"),
                          sexp(al_sym("u<"), al_sym("self_act"), al_sym("target")),
                          al_sym("target"),
                          al_sym("self_act")
                        )
                      ),
                      sexp(al_sym("lo_lk"), al_sym("i64"), sexp(al_sym("+"), al_sym("lo"), int64_t{64})),
                      sexp(al_sym("hi_lk"), al_sym("i64"), sexp(al_sym("+"), al_sym("hi"), int64_t{64})),
                      sexp(al_sym("linked"), al_sym("i64"), int64_t{0})
                    ),
                    sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lo_lk")),
                    sexp(al_sym("call-void"), "rt_spin_lock", al_sym("hi_lk")),
                    sexp(
                      al_sym("if"),
                      sexp(
                        al_sym("!="),
                        sexp(
                          al_sym("load-acq"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), al_sym("target")),
                          int64_t{88}
                        ),
                        int64_t{0}
                      ),
                      sexp(
                        al_sym("progn"),
                        sexp(al_sym("set!"), al_sym("linked"), int64_t{1}),
                        sexp(
                          al_sym("if"),
                          sexp(
                            al_sym("=="),
                            sexp(al_sym("call"), "rt_acr_otp_link_has_locked", al_sym("self_act"), al_sym("target")),
                            int64_t{0}
                          ),
                          sexp(
                            al_sym("progn"),
                            sexp(
                              al_sym("xadd"),
                              al_sym("i64"),
                              sexp(al_sym("i64->ptr"), al_sym("self_act")),
                              int64_t{208},
                              int64_t{1}
                            ),
                            sexp(
                              al_sym("xadd"),
                              al_sym("i64"),
                              sexp(al_sym("i64->ptr"), al_sym("target")),
                              int64_t{208},
                              int64_t{1}
                            ),
                            sexp(
                              al_sym("store"),
                              al_sym("i64"),
                              sexp(al_sym("i64->ptr"), al_sym("n1")),
                              int64_t{0},
                              al_sym("target")
                            ),
                            sexp(
                              al_sym("store"),
                              al_sym("i64"),
                              sexp(al_sym("i64->ptr"), al_sym("n1")),
                              int64_t{8},
                              sexp(
                                al_sym("load"),
                                al_sym("i64"),
                                sexp(al_sym("i64->ptr"), al_sym("self_act")),
                                int64_t{176}
                              )
                            ),
                            sexp(
                              al_sym("store"),
                              al_sym("i64"),
                              sexp(al_sym("i64->ptr"), al_sym("self_act")),
                              int64_t{176},
                              al_sym("n1")
                            ),
                            sexp(
                              al_sym("store"),
                              al_sym("i64"),
                              sexp(al_sym("i64->ptr"), al_sym("n2")),
                              int64_t{0},
                              al_sym("self_act")
                            ),
                            sexp(
                              al_sym("store"),
                              al_sym("i64"),
                              sexp(al_sym("i64->ptr"), al_sym("n2")),
                              int64_t{8},
                              sexp(
                                al_sym("load"),
                                al_sym("i64"),
                                sexp(al_sym("i64->ptr"), al_sym("target")),
                                int64_t{176}
                              )
                            ),
                            sexp(
                              al_sym("store"),
                              al_sym("i64"),
                              sexp(al_sym("i64->ptr"), al_sym("target")),
                              int64_t{176},
                              al_sym("n2")
                            ),
                            sexp(al_sym("set!"), al_sym("n1"), int64_t{0}),
                            sexp(al_sym("set!"), al_sym("n2"), int64_t{0})
                          )
                        )
                      )
                    ),
                    sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("hi_lk")),
                    sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lo_lk")),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("!="), al_sym("n1"), int64_t{0}),
                      sexp(al_sym("call-void"), "rt_w2p_mon_free", al_sym("n1"))
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("!="), al_sym("n2"), int64_t{0}),
                      sexp(al_sym("call-void"), "rt_w2p_mon_free", al_sym("n2"))
                    ),
                    sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("target")),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("!="), al_sym("linked"), int64_t{0}),
                      sexp(al_sym("ret"), sexp(al_sym("true")))
                    )
                  )
                )
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("load-acq"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("self_act")),
                int64_t{184}
              ),
              int64_t{0}
            ),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("call-void"),
                "rt_acr_otp_deliver_exit_sym",
                al_sym("self_act"),
                al_sym("raw_pid"),
                int64_t{3}
              ),
              sexp(al_sym("ret"), sexp(al_sym("true")))
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_msg_noproc")),
              sexp(al_sym("ret"), sexp(nullptr))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_unlink",
      sexp(sexp(al_sym("target_pid_val"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{32}),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wp"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("target_pid_val")))),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wp"), int64_t{7}), int64_t{5}),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wp"), int64_t{5})),
                  int64_t{0}
                ),
                int64_t{248}
              ),
              int64_t{72}
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_msg_not_pid")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(al_sym("call-void"), "rt_w2p_enter_multicore"),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("self_act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
            sexp(
              al_sym("raw_pid"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("target_pid_val")), int64_t{5})
                ),
                int64_t{8}
              )
            ),
            sexp(
              al_sym("dst_node"),
              al_sym("i64"),
              sexp(al_sym("shr"), al_sym("raw_pid"), int64_t{32})
            ),
            sexp(
              al_sym("dst_local"),
              al_sym("i64"),
              sexp(al_sym("and"), al_sym("raw_pid"), int64_t{4294967295LL})
            ),
            sexp(
              al_sym("my_node"),
              al_sym("i64"),
              sexp(
                al_sym("load-acq"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_node_id")),
                int64_t{0}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(al_sym("=="), al_sym("dst_node"), al_sym("my_node")),
              sexp(al_sym("=="), al_sym("dst_node"), int64_t{0})
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("target"),
                  al_sym("i64"),
                  sexp(al_sym("call"), "rt_acr_tbl_lookup", al_sym("dst_local"))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("!="), al_sym("target"), int64_t{0}),
                  sexp(al_sym("!="), al_sym("target"), al_sym("self_act"))
                ),
                sexp(
                  al_sym("let*"),
                  sexp(
                    sexp(
                      al_sym("lo"),
                      al_sym("i64"),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("u<"), al_sym("self_act"), al_sym("target")),
                        al_sym("self_act"),
                        al_sym("target")
                      )
                    ),
                    sexp(
                      al_sym("hi"),
                      al_sym("i64"),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("u<"), al_sym("self_act"), al_sym("target")),
                        al_sym("target"),
                        al_sym("self_act")
                      )
                    ),
                    sexp(al_sym("lo_lk"), al_sym("i64"), sexp(al_sym("+"), al_sym("lo"), int64_t{64})),
                    sexp(al_sym("hi_lk"), al_sym("i64"), sexp(al_sym("+"), al_sym("hi"), int64_t{64}))
                  ),
                  sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lo_lk")),
                  sexp(al_sym("call-void"), "rt_spin_lock", al_sym("hi_lk")),
                  sexp(
                    al_sym("let"),
                    sexp(
                      sexp(
                        al_sym("_r1"),
                        al_sym("i64"),
                        sexp(
                          al_sym("call"),
                          "rt_acr_otp_link_remove_locked",
                          al_sym("self_act"),
                          al_sym("target")
                        )
                      ),
                      sexp(
                        al_sym("_r2"),
                        al_sym("i64"),
                        sexp(
                          al_sym("call"),
                          "rt_acr_otp_link_remove_locked",
                          al_sym("target"),
                          al_sym("self_act")
                        )
                      )
                    ),
                    sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("hi_lk")),
                    sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lo_lk"))
                  )
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("target"), int64_t{0}),
                sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("target"))
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("target"), al_sym("self_act")),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(al_sym("mlk"), al_sym("i64"), sexp(al_sym("+"), al_sym("self_act"), int64_t{64})),
                    sexp(al_sym("st"), al_sym("i64"), int64_t{0})
                  ),
                  sexp(
                    al_sym("while"),
                    sexp(al_sym("=="), int64_t{1}, int64_t{1}),
                    sexp(al_sym("call-void"), "rt_spin_lock", al_sym("mlk")),
                    sexp(
                      al_sym("set!"),
                      al_sym("st"),
                      sexp(
                        al_sym("call"),
                        "rt_acr_otp_link_remove_lid_locked",
                        al_sym("self_act"),
                        al_sym("dst_local")
                      )
                    ),
                    sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("mlk")),
                    sexp(al_sym("if"), sexp(al_sym("!="), al_sym("st"), int64_t{2}), sexp(al_sym("break"))),
                    sexp(al_sym("sys-void"), al_sym("sched_yield"))
                  )
                )
              )
            )
          ),
          sexp(al_sym("ret"), sexp(al_sym("true")))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_pid_alive",
      sexp(sexp(al_sym("target_pid_val"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{32}),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wp"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("target_pid_val")))),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wp"), int64_t{7}), int64_t{5}),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wp"), int64_t{5})),
                  int64_t{0}
                ),
                int64_t{248}
              ),
              int64_t{72}
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_msg_not_pid")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("raw_pid"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wp"), int64_t{5})),
                int64_t{8}
              )
            ),
            sexp(
              al_sym("dst_node"),
              al_sym("i64"),
              sexp(al_sym("shr"), al_sym("raw_pid"), int64_t{32})
            ),
            sexp(
              al_sym("dst_local"),
              al_sym("i64"),
              sexp(al_sym("and"), al_sym("raw_pid"), int64_t{4294967295LL})
            ),
            sexp(
              al_sym("my_node"),
              al_sym("i64"),
              sexp(
                al_sym("load-acq"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_node_id")),
                int64_t{0}
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(al_sym("!="), al_sym("dst_node"), al_sym("my_node")),
              sexp(al_sym("!="), al_sym("dst_node"), int64_t{0})
            ),
            sexp(al_sym("ret"), sexp(al_sym("true")))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("lf"),
                al_sym("i64"),
                sexp(al_sym("call"), "rt_acr_tbl_alive_lf", al_sym("dst_local"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym(">="), al_sym("lf"), int64_t{0}),
              sexp(
                al_sym("ret"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("lf"), int64_t{0}),
                  sexp(al_sym("true")),
                  sexp(nullptr)
                )
              )
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("target"),
                al_sym("i64"),
                sexp(al_sym("call"), "rt_acr_tbl_lookup", al_sym("dst_local"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("target"), int64_t{0}),
              sexp(al_sym("ret"), sexp(nullptr))
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("live"),
                  al_sym("i64"),
                  sexp(
                    al_sym("load-acq"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("target")),
                    int64_t{88}
                  )
                )
              ),
              sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("target")),
              sexp(
                al_sym("ret"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("live"), int64_t{0}),
                  sexp(al_sym("true")),
                  sexp(nullptr)
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_trap_exit",
      sexp(sexp(al_sym("flag_val"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(al_sym("self_act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
          sexp(
            al_sym("new_f"),
            al_sym("i64"),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), sexp(al_sym("val->i64"), al_sym("flag_val")), int64_t{7}),
              int64_t{0},
              int64_t{1}
            )
          ),
          sexp(al_sym("mlk"), al_sym("i64"), sexp(al_sym("+"), al_sym("self_act"), int64_t{64})),
          sexp(al_sym("prev"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("mlk")),
        sexp(
          al_sym("set!"),
          al_sym("prev"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("self_act")),
            int64_t{184}
          )
        ),
        sexp(
          al_sym("store-rel"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("self_act")),
          int64_t{184},
          al_sym("new_f")
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("mlk")),
        sexp(
          al_sym("ret"),
          sexp(
            al_sym("if"),
            sexp(al_sym("!="), al_sym("prev"), int64_t{0}),
            sexp(al_sym("true")),
            sexp(nullptr)
          )
        )
      )
    )
  );
}

/// Collect the explicit exit-signal entry point and the reaper propagation hook.
// local
[[nodiscard]] AlVal xa_acr_links_exit_propagation() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_exit_signal",
      sexp(
        sexp(al_sym("target_pid_val"), al_sym("val")),
        sexp(al_sym("reason_val"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{32}),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("wp"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("target_pid_val")))),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wp"), int64_t{7}), int64_t{5}),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wp"), int64_t{5})),
                  int64_t{0}
                ),
                int64_t{248}
              ),
              int64_t{72}
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_msg_not_pid")),
            sexp(al_sym("ret"), sexp(nullptr))
          )
        ),
        sexp(al_sym("call-void"), "rt_w2p_enter_multicore"),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("pid_keep"), al_sym("val"), al_sym("target_pid_val")),
            sexp(al_sym("reason_keep"), al_sym("val"), al_sym("reason_val")),
            sexp(
              al_sym("kill_sym"),
              al_sym("val"),
              sexp(al_sym("call"), "rt_b_string_to_symbol", sexp(al_sym("data"), "acr_d_sym_kill"))
            ),
            sexp(
              al_sym("norm_sym"),
              al_sym("val"),
              sexp(al_sym("call"), "rt_b_string_to_symbol", sexp(al_sym("data"), "acr_d_sym_normal"))
            ),
            sexp(
              al_sym("is_kill"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("=="),
                  sexp(al_sym("val->i64"), al_sym("reason_keep")),
                  sexp(al_sym("val->i64"), al_sym("kill_sym"))
                ),
                int64_t{1},
                int64_t{0}
              )
            ),
            sexp(
              al_sym("is_norm"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("=="),
                  sexp(al_sym("val->i64"), al_sym("reason_keep")),
                  sexp(al_sym("val->i64"), al_sym("norm_sym"))
                ),
                int64_t{1},
                int64_t{0}
              )
            ),
            sexp(
              al_sym("raw_pid"),
              al_sym("i64"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("pid_keep")), int64_t{5})
                ),
                int64_t{8}
              )
            ),
            sexp(
              al_sym("dst_node"),
              al_sym("i64"),
              sexp(al_sym("shr"), al_sym("raw_pid"), int64_t{32})
            ),
            sexp(
              al_sym("dst_local"),
              al_sym("i64"),
              sexp(al_sym("and"), al_sym("raw_pid"), int64_t{4294967295LL})
            ),
            sexp(
              al_sym("my_node"),
              al_sym("i64"),
              sexp(
                al_sym("load-acq"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_node_id")),
                int64_t{0}
              )
            )
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("self_act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor"))),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("!="), al_sym("dst_node"), al_sym("my_node")),
                sexp(al_sym("!="), al_sym("dst_node"), int64_t{0})
              ),
              sexp(al_sym("ret"), sexp(al_sym("true")))
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("target"),
                  al_sym("i64"),
                  sexp(al_sym("call"), "rt_acr_tbl_lookup", al_sym("dst_local"))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("target"), int64_t{0}),
                sexp(al_sym("ret"), sexp(al_sym("true")))
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("is_kill"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("and"),
                      sexp(al_sym("=="), al_sym("target"), al_sym("self_act")),
                      sexp(
                        al_sym(">="),
                        sexp(
                          al_sym("load-acq"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), al_sym("target")),
                          int64_t{8}
                        ),
                        int64_t{0}
                      )
                    ),
                    sexp(
                      al_sym("progn"),
                      sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("target")),
                      sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_msg_killed")),
                      sexp(al_sym("ret"), sexp(al_sym("true")))
                    )
                  ),
                  sexp(al_sym("call-void"), "rt_acr_otp_force_exit", al_sym("target")),
                  sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("target")),
                  sexp(al_sym("ret"), sexp(al_sym("true")))
                )
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("trap"),
                    al_sym("i64"),
                    sexp(
                      al_sym("load-acq"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("target")),
                      int64_t{184}
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("trap"), int64_t{0}),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("=="), al_sym("is_norm"), int64_t{0}),
                      sexp(
                        al_sym("progn"),
                        sexp(
                          al_sym("if"),
                          sexp(
                            al_sym("and"),
                            sexp(al_sym("=="), al_sym("target"), al_sym("self_act")),
                            sexp(
                              al_sym(">="),
                              sexp(
                                al_sym("load-acq"),
                                al_sym("i64"),
                                sexp(al_sym("i64->ptr"), al_sym("target")),
                                int64_t{8}
                              ),
                              int64_t{0}
                            )
                          ),
                          sexp(
                            al_sym("progn"),
                            sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("target")),
                            sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_msg_killed")),
                            sexp(al_sym("ret"), sexp(al_sym("true")))
                          )
                        ),
                        sexp(al_sym("call-void"), "rt_acr_otp_force_exit", al_sym("target"))
                      )
                    ),
                    sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("target")),
                    sexp(al_sym("ret"), sexp(al_sym("true")))
                  )
                )
              ),
              sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("target")),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(al_sym("sender_pid"), al_sym("val"), sexp(al_sym("call"), "rt_acr_self")),
                  sexp(
                    al_sym("exit_sym"),
                    al_sym("val"),
                    sexp(al_sym("call"), "rt_b_string_to_symbol", sexp(al_sym("data"), "acr_d_sym_exit"))
                  ),
                  sexp(
                    al_sym("tail1"),
                    al_sym("val"),
                    sexp(al_sym("call"), "rt_b_cons", al_sym("reason_keep"), sexp(nullptr))
                  ),
                  sexp(
                    al_sym("tail2"),
                    al_sym("val"),
                    sexp(al_sym("call"), "rt_b_cons", al_sym("sender_pid"), al_sym("tail1"))
                  ),
                  sexp(
                    al_sym("msg_val"),
                    al_sym("val"),
                    sexp(al_sym("call"), "rt_b_cons", al_sym("exit_sym"), al_sym("tail2"))
                  ),
                  sexp(
                    al_sym("enc"),
                    al_sym("i64"),
                    sexp(al_sym("call"), "rt_wire_encode", al_sym("msg_val"), int64_t{256})
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("enc"), int64_t{0}),
                  sexp(
                    al_sym("let"),
                    sexp(
                      sexp(
                        al_sym("dst"),
                        al_sym("i64"),
                        sexp(al_sym("call"), "rt_acr_tbl_lookup", al_sym("dst_local"))
                      ),
                      sexp(al_sym("delivered"), al_sym("i64"), int64_t{0})
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("!="), al_sym("dst"), int64_t{0}),
                      sexp(
                        al_sym("progn"),
                        sexp(
                          al_sym("if"),
                          sexp(
                            al_sym("!="),
                            sexp(
                              al_sym("load-acq"),
                              al_sym("i64"),
                              sexp(al_sym("i64->ptr"), al_sym("dst")),
                              int64_t{184}
                            ),
                            int64_t{0}
                          ),
                          sexp(
                            al_sym("set!"),
                            al_sym("delivered"),
                            sexp(al_sym("call"), "rt_acr_deliver_msg", al_sym("dst"), al_sym("enc"), int64_t{0})
                          ),
                          sexp(
                            al_sym("if"),
                            sexp(al_sym("=="), al_sym("is_norm"), int64_t{0}),
                            sexp(
                              al_sym("if"),
                              sexp(
                                al_sym("and"),
                                sexp(al_sym("=="), al_sym("dst"), al_sym("self_act")),
                                sexp(
                                  al_sym(">="),
                                  sexp(
                                    al_sym("load-acq"),
                                    al_sym("i64"),
                                    sexp(al_sym("i64->ptr"), al_sym("dst")),
                                    int64_t{8}
                                  ),
                                  int64_t{0}
                                )
                              ),
                              sexp(
                                al_sym("progn"),
                                sexp(al_sym("call-void"), "rt_w2p_msg_free", al_sym("enc")),
                                sexp(al_sym("set!"), al_sym("enc"), int64_t{0}),
                                sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("dst")),
                                sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "acr_d_msg_killed")),
                                sexp(al_sym("ret"), sexp(al_sym("true")))
                              ),
                              sexp(al_sym("call-void"), "rt_acr_otp_force_exit", al_sym("dst"))
                            )
                          )
                        ),
                        sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("dst"))
                      )
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(
                        al_sym("and"),
                        sexp(al_sym("!="), al_sym("enc"), int64_t{0}),
                        sexp(al_sym("<="), al_sym("delivered"), int64_t{0})
                      ),
                      sexp(al_sym("call-void"), "rt_w2p_msg_free", al_sym("enc"))
                    )
                  )
                ),
                sexp(al_sym("ret"), sexp(al_sym("true")))
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_propagate_links",
      sexp(sexp(al_sym("dying_act"), al_sym("i64")), sexp(al_sym("is_err"), al_sym("i64"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("mlk"), al_sym("i64"), sexp(al_sym("+"), al_sym("dying_act"), int64_t{64})),
          sexp(al_sym("links"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("mlk")),
        sexp(
          al_sym("set!"),
          al_sym("links"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("dying_act")),
            int64_t{176}
          )
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("dying_act")),
          int64_t{176},
          int64_t{0}
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("mlk")),
        sexp(al_sym("if"), sexp(al_sym("=="), al_sym("links"), int64_t{0}), sexp(al_sym("ret"))),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("nid"),
              al_sym("i64"),
              sexp(
                al_sym("load-acq"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_node_id")),
                int64_t{0}
              )
            ),
            sexp(
              al_sym("lid"),
              al_sym("i64"),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("dying_act")),
                  int64_t{0}
                ),
                int64_t{4294967295LL}
              )
            ),
            sexp(
              al_sym("raw_pid"),
              al_sym("i64"),
              sexp(al_sym("or"), sexp(al_sym("shl"), al_sym("nid"), int64_t{32}), al_sym("lid"))
            ),
            sexp(al_sym("cur"), al_sym("i64"), al_sym("links"))
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("peer"),
                  al_sym("i64"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0}),
                    int64_t{-2}
                  )
                ),
                sexp(
                  al_sym("nxt"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{8})
                )
              ),
              sexp(al_sym("call-void"), "rt_w2p_mon_free", al_sym("cur")),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("!="), al_sym("peer"), int64_t{0}),
                  sexp(al_sym("!="), al_sym("peer"), al_sym("dying_act"))
                ),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(al_sym("plk"), al_sym("i64"), sexp(al_sym("+"), al_sym("peer"), int64_t{64})),
                    sexp(al_sym("marked"), al_sym("i64"), int64_t{0}),
                    sexp(al_sym("palive"), al_sym("i64"), int64_t{0}),
                    sexp(al_sym("ptrap"), al_sym("i64"), int64_t{0})
                  ),
                  sexp(al_sym("call-void"), "rt_spin_lock", al_sym("plk")),
                  sexp(
                    al_sym("set!"),
                    al_sym("marked"),
                    sexp(al_sym("call"), "rt_acr_otp_link_mark_locked", al_sym("peer"), al_sym("dying_act"))
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("palive"),
                    sexp(
                      al_sym("load-acq"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("peer")),
                      int64_t{88}
                    )
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("ptrap"),
                    sexp(
                      al_sym("load-acq"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("peer")),
                      int64_t{184}
                    )
                  ),
                  sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("plk")),
                  sexp(
                    al_sym("if"),
                    sexp(
                      al_sym("and"),
                      sexp(al_sym("!="), al_sym("marked"), int64_t{0}),
                      sexp(al_sym("!="), al_sym("palive"), int64_t{0})
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(al_sym("!="), al_sym("ptrap"), int64_t{0}),
                      sexp(
                        al_sym("call-void"),
                        "rt_acr_otp_deliver_exit_sym",
                        al_sym("peer"),
                        al_sym("raw_pid"),
                        sexp(
                          al_sym("if"),
                          sexp(al_sym("=="), al_sym("is_err"), int64_t{0}),
                          int64_t{0},
                          int64_t{1}
                        )
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("!="), al_sym("is_err"), int64_t{0}),
                        sexp(al_sym("call-void"), "rt_acr_otp_force_exit", al_sym("peer"))
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("!="), al_sym("marked"), int64_t{0}),
                    sexp(
                      al_sym("progn"),
                      sexp(al_sym("call-void"), "rt_spin_lock", al_sym("plk")),
                      sexp(
                        al_sym("let"),
                        sexp(
                          sexp(
                            al_sym("_r"),
                            al_sym("i64"),
                            sexp(
                              al_sym("call"),
                              "rt_acr_otp_link_unmark_locked",
                              al_sym("peer"),
                              al_sym("dying_act")
                            )
                          )
                        ),
                        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("plk"))
                      )
                    )
                  )
                )
              ),
              sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("peer")),
              sexp(al_sym("set!"), al_sym("cur"), al_sym("nxt"))
            )
          )
        )
      )
    )
  );
}

/// Collect connection lifecycle and outgoing remote-monitor bookkeeping routines.
// local
[[nodiscard]] AlVal xa_acr_links_remote_monitor_nodes() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_conn_alloc",
      nullptr,
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("lk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_conn_fl_lock")),
          sexp(al_sym("fl"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_conn_fl_head")),
          sexp(al_sym("n"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk")),
        sexp(
          al_sym("set!"),
          al_sym("n"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("fl")), int64_t{0})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("n"), int64_t{0}),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("fl")),
            int64_t{0},
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("n")), int64_t{0})
          )
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk")),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("n"), int64_t{0}),
          sexp(
            al_sym("set!"),
            al_sym("n"),
            sexp(al_sym("call"), "rt_perm_alloc_try", int64_t{48})
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("n"), int64_t{0}),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("np"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("n")))),
            sexp(al_sym("store"), al_sym("i64"), al_sym("np"), int64_t{0}, int64_t{0}),
            sexp(al_sym("store-rel"), al_sym("i64"), al_sym("np"), int64_t{8}, int64_t{-1}),
            sexp(al_sym("store-rel"), al_sym("i64"), al_sym("np"), int64_t{16}, int64_t{1}),
            sexp(al_sym("store"), al_sym("i64"), al_sym("np"), int64_t{24}, int64_t{-1}),
            sexp(al_sym("store"), al_sym("i64"), al_sym("np"), int64_t{32}, int64_t{0}),
            sexp(al_sym("store"), al_sym("i64"), al_sym("np"), int64_t{40}, int64_t{0})
          )
        ),
        sexp(al_sym("ret"), al_sym("n"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_conn_release",
      sexp(sexp(al_sym("conn"), al_sym("i64"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(al_sym("if"), sexp(al_sym("=="), al_sym("conn"), int64_t{0}), sexp(al_sym("ret"))),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("prev"),
            al_sym("i64"),
            sexp(
              al_sym("xadd"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("conn")),
              int64_t{16},
              int64_t{-1}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("prev"), int64_t{1}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(al_sym("lk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_conn_fl_lock")),
              sexp(al_sym("fl"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_conn_fl_head"))
            ),
            sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk")),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("conn")),
              int64_t{0},
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("fl")), int64_t{0})
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("fl")),
              int64_t{0},
              al_sym("conn")
            ),
            sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_conn_close",
      sexp(sexp(al_sym("conn"), al_sym("i64"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(al_sym("if"), sexp(al_sym("=="), al_sym("conn"), int64_t{0}), sexp(al_sym("ret"))),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("old_fd"), al_sym("i64"), int64_t{-1})),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("conn")),
        sexp(
          al_sym("set!"),
          al_sym("old_fd"),
          sexp(
            al_sym("load-acq"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("conn")),
            int64_t{8}
          )
        ),
        sexp(
          al_sym("store-rel"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("conn")),
          int64_t{8},
          int64_t{-1}
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("conn")),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), al_sym("old_fd"), int64_t{0}),
          sexp(al_sym("sys-void"), al_sym("close"), al_sym("old_fd"))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_rmon_alloc",
      nullptr,
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("lk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rmon_fl_lock")),
          sexp(al_sym("fl"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rmon_fl_head")),
          sexp(al_sym("n"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk")),
        sexp(
          al_sym("set!"),
          al_sym("n"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("fl")), int64_t{0})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("n"), int64_t{0}),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("fl")),
            int64_t{0},
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("n")), int64_t{0})
          )
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk")),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("n"), int64_t{0}),
          sexp(
            al_sym("set!"),
            al_sym("n"),
            sexp(al_sym("call"), "rt_perm_alloc_try", int64_t{64})
          )
        ),
        sexp(al_sym("ret"), al_sym("n"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_rmon_free",
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(al_sym("if"), sexp(al_sym("=="), al_sym("n"), int64_t{0}), sexp(al_sym("ret"))),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("lk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rmon_fl_lock")),
          sexp(al_sym("fl"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rmon_fl_head"))
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk")),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("n")),
          int64_t{0},
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("fl")), int64_t{0})
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("fl")),
          int64_t{0},
          al_sym("n")
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_rmon_add",
      sexp(
        sexp(al_sym("ref"), al_sym("i64")),
        sexp(al_sym("watcher_node"), al_sym("i64")),
        sexp(al_sym("watcher_lid"), al_sym("i64")),
        sexp(al_sym("remote_pid"), al_sym("i64")),
        sexp(al_sym("target_node"), al_sym("i64")),
        sexp(al_sym("conn_gen"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("n"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_rmon_alloc"))),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("n"), int64_t{0}),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("lk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rmon_lock")),
            sexp(al_sym("hd"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rmon_head"))
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("n")),
            int64_t{8},
            al_sym("ref")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("n")),
            int64_t{16},
            al_sym("watcher_lid")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("n")),
            int64_t{24},
            al_sym("remote_pid")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("n")),
            int64_t{32},
            al_sym("target_node")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("n")),
            int64_t{40},
            al_sym("conn_gen")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("n")),
            int64_t{48},
            al_sym("watcher_node")
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("n")),
            int64_t{56},
            int64_t{0}
          ),
          sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk")),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("n")),
            int64_t{0},
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("hd")), int64_t{0})
          ),
          sexp(
            al_sym("store-rel"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("hd")),
            int64_t{0},
            al_sym("n")
          ),
          sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk")),
          sexp(al_sym("ret"), int64_t{1})
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_rmon_take_node",
      sexp(sexp(al_sym("ref"), al_sym("i64")), sexp(al_sym("req_owner"), al_sym("i64"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("lk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rmon_lock")),
          sexp(al_sym("hd"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rmon_head")),
          sexp(al_sym("node"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("cur"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("hd")), int64_t{0})
            ),
            sexp(al_sym("prev"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("nxt"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0})
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("=="),
                    sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{8}),
                    al_sym("ref")
                  ),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("=="), al_sym("req_owner"), int64_t{0}),
                    sexp(
                      al_sym("=="),
                      sexp(
                        al_sym("load"),
                        al_sym("i64"),
                        sexp(al_sym("i64->ptr"), al_sym("cur")),
                        int64_t{16}
                      ),
                      al_sym("req_owner")
                    )
                  )
                ),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("prev"), int64_t{0}),
                    sexp(
                      al_sym("store-rel"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("hd")),
                      int64_t{0},
                      al_sym("nxt")
                    ),
                    sexp(
                      al_sym("store"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("prev")),
                      int64_t{0},
                      al_sym("nxt")
                    )
                  ),
                  sexp(al_sym("set!"), al_sym("node"), al_sym("cur")),
                  sexp(al_sym("break"))
                )
              ),
              sexp(al_sym("set!"), al_sym("prev"), al_sym("cur")),
              sexp(al_sym("set!"), al_sym("cur"), al_sym("nxt"))
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk")),
        sexp(al_sym("ret"), al_sym("node"))
      )
    )
  );
}

/// Collect the encoding and authenticated delivery routines for remote DOWN messages.
// local
[[nodiscard]] AlVal xa_acr_links_remote_monitor_delivery() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_deliver_rmon_down",
      sexp(
        sexp(al_sym("dst_act"), al_sym("i64")),
        sexp(al_sym("ref"), al_sym("i64")),
        sexp(al_sym("remote_pid"), al_sym("i64")),
        sexp(al_sym("reason_code"), al_sym("i64"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("enc"), al_sym("i64"), sexp(al_sym("call"), "rt_w2p_msg_alloc", int64_t{0}))),
        sexp(al_sym("if"), sexp(al_sym("=="), al_sym("enc"), int64_t{0}), sexp(al_sym("ret"))),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("p"),
              al_sym("ptr"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("enc"), int64_t{24}))
            ),
            sexp(al_sym("plen"), al_sym("i64"), int64_t{44})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{0},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{5})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{1},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{4})
          ),
          sexp(
            al_sym("store"),
            al_sym("i32"),
            al_sym("p"),
            int64_t{2},
            sexp(al_sym("trunc"), al_sym("i32"), int64_t{5})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{6},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{58})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{7},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{100})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{8},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{111})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{9},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{119})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{10},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{110})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{11},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{5})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{12},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{1})
          ),
          sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{13}, al_sym("ref")),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{21},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{5})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{22},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{8})
          ),
          sexp(al_sym("store"), al_sym("i64"), al_sym("p"), int64_t{23}, al_sym("remote_pid")),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{31},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{5})
          ),
          sexp(
            al_sym("store"),
            al_sym("i8"),
            al_sym("p"),
            int64_t{32},
            sexp(al_sym("trunc"), al_sym("i8"), int64_t{4})
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("reason_code"), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("store"),
                al_sym("i32"),
                al_sym("p"),
                int64_t{33},
                sexp(al_sym("trunc"), al_sym("i32"), int64_t{6})
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("p"),
                int64_t{37},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{110})
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("p"),
                int64_t{38},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{111})
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("p"),
                int64_t{39},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{114})
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("p"),
                int64_t{40},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{109})
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("p"),
                int64_t{41},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{97})
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("p"),
                int64_t{42},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{108})
              ),
              sexp(
                al_sym("store"),
                al_sym("i8"),
                al_sym("p"),
                int64_t{43},
                sexp(al_sym("trunc"), al_sym("i8"), int64_t{0})
              ),
              sexp(al_sym("set!"), al_sym("plen"), int64_t{44})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("reason_code"), int64_t{1}),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("store"),
                  al_sym("i32"),
                  al_sym("p"),
                  int64_t{33},
                  sexp(al_sym("trunc"), al_sym("i32"), int64_t{5})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{37},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{101})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{38},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{114})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{39},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{114})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{40},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{111})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{41},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{114})
                ),
                sexp(
                  al_sym("store"),
                  al_sym("i8"),
                  al_sym("p"),
                  int64_t{42},
                  sexp(al_sym("trunc"), al_sym("i8"), int64_t{0})
                ),
                sexp(al_sym("set!"), al_sym("plen"), int64_t{43})
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("reason_code"), int64_t{2}),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("store"),
                    al_sym("i32"),
                    al_sym("p"),
                    int64_t{33},
                    sexp(al_sym("trunc"), al_sym("i32"), int64_t{6})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{37},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{110})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{38},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{111})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{39},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{112})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{40},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{114})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{41},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{111})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{42},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{99})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{43},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{0})
                  ),
                  sexp(al_sym("set!"), al_sym("plen"), int64_t{44})
                ),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("store"),
                    al_sym("i32"),
                    al_sym("p"),
                    int64_t{33},
                    sexp(al_sym("trunc"), al_sym("i32"), int64_t{13})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{37},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{58})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{38},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{110})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{39},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{111})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{40},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{99})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{41},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{111})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{42},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{110})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{43},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{110})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{44},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{101})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{45},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{99})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{46},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{116})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{47},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{105})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{48},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{111})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{49},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{110})
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i8"),
                    al_sym("p"),
                    int64_t{50},
                    sexp(al_sym("trunc"), al_sym("i8"), int64_t{0})
                  ),
                  sexp(al_sym("set!"), al_sym("plen"), int64_t{51})
                )
              )
            )
          ),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("enc")),
            int64_t{16},
            al_sym("plen")
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("<="),
              sexp(al_sym("call"), "rt_acr_deliver_msg", al_sym("dst_act"), al_sym("enc"), int64_t{0}),
              int64_t{0}
            ),
            sexp(al_sym("call-void"), "rt_w2p_msg_free", al_sym("enc"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_rmon_handle_down",
      sexp(
        sexp(al_sym("peer_node"), al_sym("i64")),
        sexp(al_sym("conn_gen"), al_sym("i64")),
        sexp(al_sym("ref"), al_sym("i64")),
        sexp(al_sym("remote_pid"), al_sym("i64")),
        sexp(al_sym("reason_code"), al_sym("i64"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("<"), al_sym("reason_code"), int64_t{0}),
          sexp(al_sym(">"), al_sym("reason_code"), int64_t{3}),
          sexp(
            al_sym("!="),
            sexp(al_sym("shr"), al_sym("remote_pid"), int64_t{32}),
            al_sym("peer_node")
          )
        ),
        sexp(al_sym("ret"))
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("lk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rmon_lock")),
          sexp(al_sym("hd"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rmon_head")),
          sexp(al_sym("wl"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("node"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("cur"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("hd")), int64_t{0})
            ),
            sexp(al_sym("prev"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("nxt"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0})
                ),
                sexp(al_sym("cp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cur")))
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("=="),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{8}),
                    al_sym("ref")
                  ),
                  sexp(
                    al_sym("=="),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{24}),
                    al_sym("remote_pid")
                  ),
                  sexp(
                    al_sym("=="),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{32}),
                    al_sym("peer_node")
                  ),
                  sexp(
                    al_sym("=="),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{40}),
                    al_sym("conn_gen")
                  )
                ),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("prev"), int64_t{0}),
                    sexp(
                      al_sym("store-rel"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("hd")),
                      int64_t{0},
                      al_sym("nxt")
                    ),
                    sexp(
                      al_sym("store"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("prev")),
                      int64_t{0},
                      al_sym("nxt")
                    )
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("wl"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{16})
                  ),
                  sexp(al_sym("set!"), al_sym("node"), al_sym("cur")),
                  sexp(al_sym("break"))
                )
              ),
              sexp(al_sym("set!"), al_sym("prev"), al_sym("cur")),
              sexp(al_sym("set!"), al_sym("cur"), al_sym("nxt"))
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk")),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("node"), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_acr_rmon_free", al_sym("node")),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("wact"),
                  al_sym("i64"),
                  sexp(al_sym("call"), "rt_acr_tbl_lookup", al_sym("wl"))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("!="), al_sym("wact"), int64_t{0}),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("call-void"),
                    "rt_acr_deliver_rmon_down",
                    al_sym("wact"),
                    al_sym("ref"),
                    al_sym("remote_pid"),
                    al_sym("reason_code")
                  ),
                  sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("wact"))
                )
              )
            )
          )
        )
      )
    )
  );
}

/// Collect generation-scoped remote-monitor cleanup and incoming watcher allocation.
// local
[[nodiscard]] AlVal xa_acr_links_remote_monitor_cleanup() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_rmon_flush_node_gen",
      sexp(sexp(al_sym("peer_node"), al_sym("i64")), sexp(al_sym("conn_gen"), al_sym("i64"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("=="),
          sexp(
            al_sym("load-acq"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_rmon_head")),
            int64_t{0}
          ),
          int64_t{0}
        ),
        sexp(al_sym("ret"))
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("lk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rmon_lock")),
          sexp(al_sym("hd"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rmon_head")),
          sexp(al_sym("detached"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("cur"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("hd")), int64_t{0})
            ),
            sexp(al_sym("prev"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("nxt"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0})
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("=="),
                    sexp(
                      al_sym("load"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("cur")),
                      int64_t{32}
                    ),
                    al_sym("peer_node")
                  ),
                  sexp(
                    al_sym("=="),
                    sexp(
                      al_sym("load"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("cur")),
                      int64_t{40}
                    ),
                    al_sym("conn_gen")
                  )
                ),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("prev"), int64_t{0}),
                    sexp(
                      al_sym("store-rel"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("hd")),
                      int64_t{0},
                      al_sym("nxt")
                    ),
                    sexp(
                      al_sym("store"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("prev")),
                      int64_t{0},
                      al_sym("nxt")
                    )
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("cur")),
                    int64_t{0},
                    al_sym("detached")
                  ),
                  sexp(al_sym("set!"), al_sym("detached"), al_sym("cur"))
                ),
                sexp(al_sym("set!"), al_sym("prev"), al_sym("cur"))
              ),
              sexp(al_sym("set!"), al_sym("cur"), al_sym("nxt"))
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk")),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("c"), al_sym("i64"), al_sym("detached"))),
          sexp(
            al_sym("while"),
            sexp(al_sym("!="), al_sym("c"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("nxt"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("c")), int64_t{0})
                ),
                sexp(
                  al_sym("ref"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("c")), int64_t{8})
                ),
                sexp(
                  al_sym("wl"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("c")), int64_t{16})
                ),
                sexp(
                  al_sym("rp"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("c")), int64_t{24})
                )
              ),
              sexp(al_sym("call-void"), "rt_acr_rmon_free", al_sym("c")),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("wact"),
                    al_sym("i64"),
                    sexp(al_sym("call"), "rt_acr_tbl_lookup", al_sym("wl"))
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("wact"), int64_t{0}),
                  sexp(
                    al_sym("progn"),
                    sexp(
                      al_sym("call-void"),
                      "rt_acr_deliver_rmon_down",
                      al_sym("wact"),
                      al_sym("ref"),
                      al_sym("rp"),
                      int64_t{3}
                    ),
                    sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("wact"))
                  )
                )
              ),
              sexp(al_sym("set!"), al_sym("c"), al_sym("nxt"))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_rmon_purge_watcher",
      sexp(sexp(al_sym("watcher_lid"), al_sym("i64"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("lk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rmon_lock")),
          sexp(al_sym("hd"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rmon_head")),
          sexp(al_sym("detached"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("cur"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("hd")), int64_t{0})
            ),
            sexp(al_sym("prev"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("nxt"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0})
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("=="),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("cur")),
                    int64_t{16}
                  ),
                  al_sym("watcher_lid")
                ),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("prev"), int64_t{0}),
                    sexp(
                      al_sym("store-rel"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("hd")),
                      int64_t{0},
                      al_sym("nxt")
                    ),
                    sexp(
                      al_sym("store"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("prev")),
                      int64_t{0},
                      al_sym("nxt")
                    )
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("cur")),
                    int64_t{0},
                    al_sym("detached")
                  ),
                  sexp(al_sym("set!"), al_sym("detached"), al_sym("cur"))
                ),
                sexp(al_sym("set!"), al_sym("prev"), al_sym("cur"))
              ),
              sexp(al_sym("set!"), al_sym("cur"), al_sym("nxt"))
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk")),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("c"), al_sym("i64"), al_sym("detached"))),
          sexp(
            al_sym("while"),
            sexp(al_sym("!="), al_sym("c"), int64_t{0}),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(al_sym("cp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("c"))),
                sexp(
                  al_sym("nxt"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{0})
                ),
                sexp(
                  al_sym("ref"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{8})
                ),
                sexp(
                  al_sym("rp"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{24})
                ),
                sexp(
                  al_sym("tn"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{32})
                ),
                sexp(
                  al_sym("cgen"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{40})
                ),
                sexp(
                  al_sym("wn"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{48})
                )
              ),
              sexp(al_sym("call-void"), "rt_acr_rmon_free", al_sym("c")),
              sexp(
                al_sym("call-void"),
                "rt_acr_node_send_demon_async",
                al_sym("rp"),
                al_sym("tn"),
                al_sym("wn"),
                al_sym("watcher_lid"),
                al_sym("ref"),
                al_sym("cgen")
              ),
              sexp(al_sym("set!"), al_sym("c"), al_sym("nxt"))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_rwatch_alloc",
      nullptr,
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("lk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rwatch_fl_lock")),
          sexp(al_sym("fl"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rwatch_fl_head")),
          sexp(al_sym("n"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk")),
        sexp(
          al_sym("set!"),
          al_sym("n"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("fl")), int64_t{0})
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("n"), int64_t{0}),
          sexp(
            al_sym("store"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("fl")),
            int64_t{0},
            sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("n")), int64_t{0})
          )
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk")),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("n"), int64_t{0}),
          sexp(
            al_sym("set!"),
            al_sym("n"),
            sexp(al_sym("call"), "rt_perm_alloc_try", int64_t{64})
          )
        ),
        sexp(al_sym("ret"), al_sym("n"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_rwatch_free",
      sexp(sexp(al_sym("n"), al_sym("i64"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(al_sym("if"), sexp(al_sym("=="), al_sym("n"), int64_t{0}), sexp(al_sym("ret"))),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("lk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rwatch_fl_lock")),
          sexp(al_sym("fl"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rwatch_fl_head"))
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("lk")),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("n")),
          int64_t{0},
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("fl")), int64_t{0})
        ),
        sexp(
          al_sym("store"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("fl")),
          int64_t{0},
          al_sym("n")
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("lk"))
      )
    )
  );
}

/// Collect the operations that attach, remove and purge incoming watchers.
// local
[[nodiscard]] AlVal xa_acr_links_remote_watcher_registry() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_rwatch_attach",
      sexp(
        sexp(al_sym("target_lid"), al_sym("i64")),
        sexp(al_sym("remote_pid"), al_sym("i64")),
        sexp(al_sym("watcher_node"), al_sym("i64")),
        sexp(al_sym("watcher_lid"), al_sym("i64")),
        sexp(al_sym("ref"), al_sym("i64")),
        sexp(al_sym("conn"), al_sym("i64"))
      ),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("conn"), int64_t{0}),
        sexp(al_sym("ret"), int64_t{-1})
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("target"),
            al_sym("i64"),
            sexp(al_sym("call"), "rt_acr_tbl_lookup", al_sym("target_lid"))
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("target"), int64_t{0}),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("rn"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_rwatch_alloc"))),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("rn"), int64_t{0}),
            sexp(
              al_sym("progn"),
              sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("target")),
              sexp(al_sym("ret"), int64_t{-1})
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(al_sym("mlk"), al_sym("i64"), sexp(al_sym("+"), al_sym("target"), int64_t{64})),
              sexp(al_sym("status"), al_sym("i64"), int64_t{0})
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("rn")),
              int64_t{8},
              al_sym("target_lid")
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("rn")),
              int64_t{16},
              al_sym("remote_pid")
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("rn")),
              int64_t{24},
              al_sym("watcher_node")
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("rn")),
              int64_t{32},
              al_sym("watcher_lid")
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("rn")),
              int64_t{40},
              al_sym("ref")
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("rn")),
              int64_t{48},
              al_sym("conn")
            ),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("rn")),
              int64_t{56},
              int64_t{0}
            ),
            sexp(al_sym("call-void"), "rt_spin_lock", al_sym("mlk")),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("!="),
                sexp(
                  al_sym("load-acq"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("target")),
                  int64_t{88}
                ),
                int64_t{0}
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(al_sym("rlk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rwatch_lock")),
                  sexp(al_sym("rhd"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rwatch_head")),
                  sexp(al_sym("dup"), al_sym("i64"), int64_t{0})
                ),
                sexp(al_sym("call-void"), "rt_spin_lock", al_sym("rlk")),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("cur"),
                      al_sym("i64"),
                      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("rhd")), int64_t{0})
                    )
                  ),
                  sexp(
                    al_sym("while"),
                    sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
                    sexp(
                      al_sym("let"),
                      sexp(sexp(al_sym("cp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cur")))),
                      sexp(
                        al_sym("if"),
                        sexp(
                          al_sym("and"),
                          sexp(
                            al_sym("=="),
                            sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{24}),
                            al_sym("watcher_node")
                          ),
                          sexp(
                            al_sym("=="),
                            sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{32}),
                            al_sym("watcher_lid")
                          ),
                          sexp(
                            al_sym("=="),
                            sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{40}),
                            al_sym("ref")
                          )
                        ),
                        sexp(
                          al_sym("progn"),
                          sexp(al_sym("set!"), al_sym("dup"), int64_t{1}),
                          sexp(al_sym("break"))
                        )
                      )
                    ),
                    sexp(
                      al_sym("set!"),
                      al_sym("cur"),
                      sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0})
                    )
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("dup"), int64_t{0}),
                  sexp(al_sym("set!"), al_sym("status"), int64_t{2}),
                  sexp(
                    al_sym("let"),
                    sexp(
                      sexp(
                        al_sym("gcnt"),
                        al_sym("i64"),
                        sexp(
                          al_sym("load-acq"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_rwatch_cnt")),
                          int64_t{0}
                        )
                      ),
                      sexp(
                        al_sym("ccnt"),
                        al_sym("i64"),
                        sexp(
                          al_sym("load"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), al_sym("conn")),
                          int64_t{32}
                        )
                      )
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(
                        al_sym("or"),
                        sexp(al_sym(">="), al_sym("ccnt"), int64_t{4096}),
                        sexp(al_sym(">="), al_sym("gcnt"), int64_t{16384})
                      ),
                      sexp(al_sym("set!"), al_sym("status"), int64_t{-1}),
                      sexp(
                        al_sym("progn"),
                        sexp(
                          al_sym("xadd"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), al_sym("conn")),
                          int64_t{16},
                          int64_t{1}
                        ),
                        sexp(
                          al_sym("store"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), al_sym("conn")),
                          int64_t{32},
                          sexp(al_sym("+"), al_sym("ccnt"), int64_t{1})
                        ),
                        sexp(
                          al_sym("store"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), al_sym("rn")),
                          int64_t{0},
                          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("rhd")), int64_t{0})
                        ),
                        sexp(
                          al_sym("store-rel"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), al_sym("rhd")),
                          int64_t{0},
                          al_sym("rn")
                        ),
                        sexp(
                          al_sym("xadd"),
                          al_sym("i64"),
                          sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_rwatch_cnt")),
                          int64_t{0},
                          int64_t{1}
                        ),
                        sexp(al_sym("set!"), al_sym("status"), int64_t{1})
                      )
                    )
                  )
                ),
                sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("rlk"))
              )
            ),
            sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("mlk")),
            sexp(al_sym("call-void"), "rt_acr_desc_release", al_sym("target")),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("status"), int64_t{1}),
              sexp(al_sym("call-void"), "rt_acr_rwatch_free", al_sym("rn"))
            ),
            sexp(al_sym("ret"), al_sym("status"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_rwatch_remove",
      sexp(
        sexp(al_sym("conn"), al_sym("i64")),
        sexp(al_sym("target_lid"), al_sym("i64")),
        sexp(al_sym("watcher_node"), al_sym("i64")),
        sexp(al_sym("watcher_lid"), al_sym("i64")),
        sexp(al_sym("ref"), al_sym("i64"))
      ),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("=="), al_sym("conn"), int64_t{0}),
          sexp(
            al_sym("=="),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_rwatch_cnt")),
              int64_t{0}
            ),
            int64_t{0}
          )
        ),
        sexp(al_sym("ret"))
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("rlk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rwatch_lock")),
          sexp(al_sym("rhd"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rwatch_head")),
          sexp(al_sym("found"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("rlk")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("cur"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("rhd")), int64_t{0})
            ),
            sexp(al_sym("prev"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("nxt"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0})
                ),
                sexp(al_sym("cp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("cur")))
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("=="),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{48}),
                    al_sym("conn")
                  ),
                  sexp(
                    al_sym("=="),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{8}),
                    al_sym("target_lid")
                  ),
                  sexp(
                    al_sym("=="),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{24}),
                    al_sym("watcher_node")
                  ),
                  sexp(
                    al_sym("=="),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{32}),
                    al_sym("watcher_lid")
                  ),
                  sexp(
                    al_sym("=="),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{40}),
                    al_sym("ref")
                  )
                ),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("prev"), int64_t{0}),
                    sexp(
                      al_sym("store-rel"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("rhd")),
                      int64_t{0},
                      al_sym("nxt")
                    ),
                    sexp(
                      al_sym("store"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("prev")),
                      int64_t{0},
                      al_sym("nxt")
                    )
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("conn")),
                    int64_t{32},
                    sexp(
                      al_sym("-"),
                      sexp(
                        al_sym("load"),
                        al_sym("i64"),
                        sexp(al_sym("i64->ptr"), al_sym("conn")),
                        int64_t{32}
                      ),
                      int64_t{1}
                    )
                  ),
                  sexp(
                    al_sym("xadd"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_rwatch_cnt")),
                    int64_t{0},
                    int64_t{-1}
                  ),
                  sexp(al_sym("set!"), al_sym("found"), al_sym("cur")),
                  sexp(al_sym("break"))
                )
              ),
              sexp(al_sym("set!"), al_sym("prev"), al_sym("cur")),
              sexp(al_sym("set!"), al_sym("cur"), al_sym("nxt"))
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("rlk")),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), al_sym("found"), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_acr_rwatch_free", al_sym("found")),
            sexp(al_sym("call-void"), "rt_acr_conn_release", al_sym("conn"))
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_rwatch_purge_conn",
      sexp(sexp(al_sym("conn"), al_sym("i64"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("=="), al_sym("conn"), int64_t{0}),
          sexp(
            al_sym("=="),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_rwatch_cnt")),
              int64_t{0}
            ),
            int64_t{0}
          )
        ),
        sexp(al_sym("ret"))
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("rlk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rwatch_lock")),
          sexp(al_sym("rhd"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rwatch_head")),
          sexp(al_sym("detached"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("removed"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("rlk")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("cur"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("rhd")), int64_t{0})
            ),
            sexp(al_sym("prev"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("nxt"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0})
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("=="),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("cur")),
                    int64_t{48}
                  ),
                  al_sym("conn")
                ),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("prev"), int64_t{0}),
                    sexp(
                      al_sym("store-rel"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("rhd")),
                      int64_t{0},
                      al_sym("nxt")
                    ),
                    sexp(
                      al_sym("store"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("prev")),
                      int64_t{0},
                      al_sym("nxt")
                    )
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("cur")),
                    int64_t{0},
                    al_sym("detached")
                  ),
                  sexp(al_sym("set!"), al_sym("detached"), al_sym("cur")),
                  sexp(
                    al_sym("set!"),
                    al_sym("removed"),
                    sexp(al_sym("+"), al_sym("removed"), int64_t{1})
                  )
                ),
                sexp(al_sym("set!"), al_sym("prev"), al_sym("cur"))
              ),
              sexp(al_sym("set!"), al_sym("cur"), al_sym("nxt"))
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("removed"), int64_t{0}),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("store"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("conn")),
              int64_t{32},
              sexp(
                al_sym("-"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("conn")),
                  int64_t{32}
                ),
                al_sym("removed")
              )
            ),
            sexp(
              al_sym("xadd"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_rwatch_cnt")),
              int64_t{0},
              sexp(al_sym("-"), int64_t{0}, al_sym("removed"))
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("rlk")),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("c"), al_sym("i64"), al_sym("detached"))),
          sexp(
            al_sym("while"),
            sexp(al_sym("!="), al_sym("c"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("nxt"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("c")), int64_t{0})
                )
              ),
              sexp(al_sym("call-void"), "rt_acr_rwatch_free", al_sym("c")),
              sexp(al_sym("call-void"), "rt_acr_conn_release", al_sym("conn")),
              sexp(al_sym("set!"), al_sym("c"), al_sym("nxt"))
            )
          )
        )
      )
    )
  );
}

/// Collect the reaper notification and outgoing demonitor routines.
// local
[[nodiscard]] AlVal xa_acr_links_remote_watch_exit() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_acr_rwatch_on_exit",
      sexp(sexp(al_sym("target_lid"), al_sym("i64")), sexp(al_sym("is_err"), al_sym("i64"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("rlk"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rwatch_lock")),
          sexp(al_sym("rhd"), al_sym("i64"), sexp(al_sym("sym-addr"), "acr_rwatch_head")),
          sexp(al_sym("detached"), al_sym("i64"), int64_t{0}),
          sexp(al_sym("removed"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("rlk")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("cur"),
              al_sym("i64"),
              sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("rhd")), int64_t{0})
            ),
            sexp(al_sym("prev"), al_sym("i64"), int64_t{0})
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("!="), al_sym("cur"), int64_t{0}),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("nxt"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{0})
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("=="),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cur")), int64_t{8}),
                  al_sym("target_lid")
                ),
                sexp(
                  al_sym("let"),
                  sexp(
                    sexp(
                      al_sym("cn"),
                      al_sym("i64"),
                      sexp(
                        al_sym("load"),
                        al_sym("i64"),
                        sexp(al_sym("i64->ptr"), al_sym("cur")),
                        int64_t{48}
                      )
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("=="), al_sym("prev"), int64_t{0}),
                    sexp(
                      al_sym("store-rel"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("rhd")),
                      int64_t{0},
                      al_sym("nxt")
                    ),
                    sexp(
                      al_sym("store"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("prev")),
                      int64_t{0},
                      al_sym("nxt")
                    )
                  ),
                  sexp(
                    al_sym("if"),
                    sexp(al_sym("!="), al_sym("cn"), int64_t{0}),
                    sexp(
                      al_sym("store"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("cn")),
                      int64_t{32},
                      sexp(
                        al_sym("-"),
                        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("cn")), int64_t{32}),
                        int64_t{1}
                      )
                    )
                  ),
                  sexp(
                    al_sym("store"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("cur")),
                    int64_t{0},
                    al_sym("detached")
                  ),
                  sexp(al_sym("set!"), al_sym("detached"), al_sym("cur")),
                  sexp(
                    al_sym("set!"),
                    al_sym("removed"),
                    sexp(al_sym("+"), al_sym("removed"), int64_t{1})
                  )
                ),
                sexp(al_sym("set!"), al_sym("prev"), al_sym("cur"))
              ),
              sexp(al_sym("set!"), al_sym("cur"), al_sym("nxt"))
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">"), al_sym("removed"), int64_t{0}),
          sexp(
            al_sym("xadd"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "acr_rwatch_cnt")),
            int64_t{0},
            sexp(al_sym("-"), int64_t{0}, al_sym("removed"))
          )
        ),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("rlk")),
        sexp(
          al_sym("let"),
          sexp(
            sexp(al_sym("c"), al_sym("i64"), al_sym("detached")),
            sexp(
              al_sym("rc"),
              al_sym("i64"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("is_err"), int64_t{0}),
                int64_t{0},
                int64_t{1}
              )
            )
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("!="), al_sym("c"), int64_t{0}),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("nxt"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("c")), int64_t{0})
                ),
                sexp(
                  al_sym("rpid"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("c")), int64_t{16})
                ),
                sexp(
                  al_sym("wl"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("c")), int64_t{32})
                ),
                sexp(
                  al_sym("ref"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("c")), int64_t{40})
                ),
                sexp(
                  al_sym("conn"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("c")), int64_t{48})
                )
              ),
              sexp(al_sym("call-void"), "rt_acr_rwatch_free", al_sym("c")),
              sexp(
                al_sym("call-void"),
                "rt_acr_node_send_down_async",
                al_sym("conn"),
                al_sym("rpid"),
                al_sym("wl"),
                al_sym("ref"),
                al_sym("rc")
              ),
              sexp(al_sym("set!"), al_sym("c"), al_sym("nxt"))
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_acr_demonitor",
      sexp(sexp(al_sym("ref_val"), al_sym("val"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w1s_chk_cap", int64_t{32}),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("ref_val")))),
        sexp(
          al_sym("if"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{0}),
          sexp(al_sym("ret"), sexp(al_sym("true")))
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("ref"), al_sym("i64"), sexp(al_sym("sar"), al_sym("w"), int64_t{3}))),
          sexp(
            al_sym("if"),
            sexp(al_sym("<="), al_sym("ref"), int64_t{0}),
            sexp(al_sym("ret"), sexp(al_sym("true")))
          ),
          sexp(al_sym("call-void"), "rt_w2p_enter_multicore"),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(al_sym("self_act"), al_sym("i64"), sexp(al_sym("call"), "rt_acr_current_actor")),
              sexp(
                al_sym("my_lid"),
                al_sym("i64"),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("load"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("self_act")),
                    int64_t{0}
                  ),
                  int64_t{4294967295LL}
                )
              ),
              sexp(
                al_sym("node"),
                al_sym("i64"),
                sexp(al_sym("call"), "rt_acr_rmon_take_node", al_sym("ref"), al_sym("my_lid"))
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("node"), int64_t{0}),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(al_sym("np"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("node"))),
                  sexp(
                    al_sym("rpid"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("np"), int64_t{24})
                  ),
                  sexp(
                    al_sym("tn"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("np"), int64_t{32})
                  ),
                  sexp(
                    al_sym("cgen"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("np"), int64_t{40})
                  ),
                  sexp(
                    al_sym("wn"),
                    al_sym("i64"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("np"), int64_t{48})
                  )
                ),
                sexp(al_sym("call-void"), "rt_acr_rmon_free", al_sym("node")),
                sexp(
                  al_sym("call-void"),
                  "rt_acr_node_send_demon_async",
                  al_sym("rpid"),
                  al_sym("tn"),
                  al_sym("wn"),
                  al_sym("my_lid"),
                  al_sym("ref"),
                  al_sym("cgen")
                )
              )
            ),
            sexp(al_sym("ret"), sexp(al_sym("true")))
          )
        )
      )
    )
  );
}

/// Return the ACR supervision and remote-monitor runtime routines in manifest order.
[[nodiscard]] AlVal xa_acr_links_routines() {
  return xa_append_fast(
    xa_acr_links_link_nodes(),
    xa_append_fast(
      xa_acr_links_exit_delivery(),
      xa_append_fast(
        xa_acr_links_link_api(),
        xa_append_fast(
          xa_acr_links_exit_propagation(),
          xa_append_fast(
            xa_acr_links_remote_monitor_nodes(),
            xa_append_fast(
              xa_acr_links_remote_monitor_delivery(),
              xa_append_fast(
                xa_acr_links_remote_monitor_cleanup(),
                xa_append_fast(xa_acr_links_remote_watcher_registry(), xa_acr_links_remote_watch_exit())
              )
            )
          )
        )
      )
    )
  );
}

/// Return the exact signature allowlist matching every (routine ...) in xa-acr-links-routines.
[[nodiscard]] AlVal xa_acr_links_expected_sigs() {
  return al_list(
    al_list("rt_acr_otp_link_has_locked", al_list("i64", "i64"), al_list("i64")),
    al_list("rt_acr_otp_link_remove_locked", al_list("i64", "i64"), al_list("i64")),
    al_list("rt_acr_otp_link_remove_lid_locked", al_list("i64", "i64"), al_list("i64")),
    al_list("rt_acr_otp_link_mark_locked", al_list("i64", "i64"), al_list("i64")),
    al_list("rt_acr_otp_link_unmark_locked", al_list("i64", "i64"), al_list("i64")),
    al_list("rt_acr_otp_force_exit", al_list("i64"), nullptr),
    al_list("rt_acr_otp_deliver_exit_sym", al_list("i64", "i64", "i64"), nullptr),
    al_list("rt_acr_link", al_list("val"), al_list("val")),
    al_list("rt_acr_unlink", al_list("val"), al_list("val")),
    al_list("rt_acr_pid_alive", al_list("val"), al_list("val")),
    al_list("rt_acr_trap_exit", al_list("val"), al_list("val")),
    al_list("rt_acr_exit_signal", al_list("val", "val"), al_list("val")),
    al_list("rt_acr_propagate_links", al_list("i64", "i64"), nullptr),
    al_list("rt_acr_conn_alloc", nullptr, al_list("i64")),
    al_list("rt_acr_conn_release", al_list("i64"), nullptr),
    al_list("rt_acr_conn_close", al_list("i64"), nullptr),
    al_list("rt_acr_rmon_alloc", nullptr, al_list("i64")),
    al_list("rt_acr_rmon_free", al_list("i64"), nullptr),
    al_list(
      "rt_acr_rmon_add",
      al_list("i64", "i64", "i64", "i64", "i64", "i64"),
      al_list("i64")
    ),
    al_list("rt_acr_rmon_take_node", al_list("i64", "i64"), al_list("i64")),
    al_list("rt_acr_deliver_rmon_down", al_list("i64", "i64", "i64", "i64"), nullptr),
    al_list("rt_acr_rmon_handle_down", al_list("i64", "i64", "i64", "i64", "i64"), nullptr),
    al_list("rt_acr_rmon_flush_node_gen", al_list("i64", "i64"), nullptr),
    al_list("rt_acr_rmon_purge_watcher", al_list("i64"), nullptr),
    al_list("rt_acr_rwatch_alloc", nullptr, al_list("i64")),
    al_list("rt_acr_rwatch_free", al_list("i64"), nullptr),
    al_list(
      "rt_acr_rwatch_attach",
      al_list("i64", "i64", "i64", "i64", "i64", "i64"),
      al_list("i64")
    ),
    al_list("rt_acr_rwatch_remove", al_list("i64", "i64", "i64", "i64", "i64"), nullptr),
    al_list("rt_acr_rwatch_purge_conn", al_list("i64"), nullptr),
    al_list("rt_acr_rwatch_on_exit", al_list("i64", "i64"), nullptr),
    al_list("rt_acr_demonitor", al_list("val"), al_list("val"))
  );
}


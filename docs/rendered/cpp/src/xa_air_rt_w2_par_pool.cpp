// [Alien pure view (cpp) | 26 fns, 0 structs | 0 effectful]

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
template <typename C1, typename C2> inline auto al_append(C1 a, const C2& b) {
  if constexpr (requires { a.insert(a.end(), b.begin(), b.end()); }) a.insert(a.end(), b.begin(), b.end());
  else { (void)b; }
  return a;
}

/// Compact Wave 2 parallel work-stealing pool routines (part 1).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_1() {
  return xa_std_parse_lisp("(routine\"rt_w2p_in_jit_call_p\"nil i64(let((node i64(load i64(i64->ptr(+(tc-load base)400))0)))(while(!= node 0)(if(!=(load i64(i64->ptr(+ node 33554352))0)2)(ret 1))(set! node(load i64(i64->ptr(+ node 33554424))0)))(ret 0)))(routine\"rt_w2p_run_fresh_arena\"((th val)(direct i64))->(val)($x9(d(tc-load arena-depth))($x13 d(ret($x12 direct(call\"rt_w2p_call_clo_barrier\"th 0 0)(call-rt\"rt_b_xa_try\"th))))($x8(tc(tc-load base)cd(if(u> d 64)64 d)nb(shl cd 5)sbuf(ptr->i64(alloca 2560))abase(tc-load arena-base)aep(tc-load arena-epoch)ep0(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt)))(memcpy(i64->ptr sbuf)(i64->ptr(+ tc 63424))nb)(if(> cd 1)(memcpy(i64->ptr(+ sbuf 2048))(i64->ptr(+ tc 72192))(shl cd 3)))(tc-store arena-depth 0)(tc-store arena-base 0)(tc-store arena-epoch 0)(let((res val($x12 direct(call\"rt_w2p_call_clo_barrier\"th 0 0)(call-rt\"rt_b_xa_try\"th))))(memcpy(i64->ptr(+ tc 63424))(i64->ptr sbuf)nb)(if(> cd 1)(memcpy(i64->ptr(+ tc 72192))(i64->ptr(+ sbuf 2048))(shl cd 3)))(tc-store arena-depth cd)(tc-store arena-epoch aep)(if(!=(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt))ep0)($x9(ns(tc-load nursery-start)i 0)(while(< i cd)($x45(+(+ tc 63424)(shl i 5))0 ns)(set! i(+ i 1)))(tc-store arena-base ns))(tc-store arena-base abase))($x9(top(+(+ tc 63424)(shl(- cd 1)5)))($x45 top 16(or($x6 top 16)1)))(ret res)))))(routine\"rt_w2p_try_fresh_arena\"((th val))->(val)(tailcall\"rt_w2p_run_fresh_arena\"th 0))(routine\"rt_w2p_task_fresh_arena\"((th val))->(val)($x16(==(tc-load sandbox)0)\"rt_w2p_run_fresh_arena\"th 1)(let*((res val(call\"rt_w2p_run_fresh_arena\"th 0))(rp ptr(i64->ptr(-(val->i64 res)5)))(tag val(load val rp 16))(payload val(load val rp 24)))($x14(!=(call\"rt_w2p_is_ok_sym\"tag)0)payload)(call-void\"rt_fatal_str\"payload)(ret(nil))))(routine\"rt_w2p_task_vec_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(fn val(load val sp 40))(av val(load val sp 48)))(ret(call-rt\"rt_call_clo_vec\"fn av))))(routine\"rt_w2p_task_fresh_p\"nil i64(if(==(tc-load arena-depth)0)(ret 0))(let((sb i64(tc-load sandbox)))(ret(if(or(== sb 0)(== sb 3))1 0))))(routine\"rt_call_clo_task\"((clo val)($x7 argc argv_i))->(val)($x16(and(== argc 0)(!=(call\"rt_w2p_task_fresh_p\")0))\"rt_w2p_task_fresh_arena\"clo)(tailcall\"rt_w2p_call_clo_barrier\"clo argc argv_i))(routine\"rt_w2p_call_clo_barrier\"((clo val)($x7 argc argv_i))->(val)(let((saved_ct i64(tc-load catch-top)))($x13 saved_ct(ret(call-rt\"rt_call_clo\"clo argc argv_i)))($x8(tc(tc-load base)rec(+ saved_ct 32))(if(== rec(+ tc 63392))(set! rec(+ tc 66624))($x11(u>= rec(+ tc 69632))(call-void\"rt_err_catch_depth\")(ret(nil))))(let((rp ptr(i64->ptr rec)))($x3 rp 0 saved_ct 8(fp-get)16(ptr->i64(alloca 8))24(sym-addr\"rt_bad_ret\"))(tc-store catch-top rec)(let((res val(call-rt\"rt_call_clo\"clo argc argv_i)))(tc-store catch-top saved_ct)(ret res))))))(routine\"rt_call_clo_task_vec\"((clo val)(args_vec val))->(val)(if(!=(call\"rt_w2p_task_fresh_p\")0)(let((th val(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_task_vec_entry\")0 2(nil))))($x50(-(val->i64 th)4)40 clo)($x50(-(val->i64 th)4)48 args_vec)(tailcall\"rt_w2p_task_fresh_arena\"th)))(let((saved_ct i64(tc-load catch-top)))($x13 saved_ct(ret(call-rt\"rt_call_clo_vec\"clo args_vec)))($x8(tc(tc-load base)rec(+ saved_ct 32))(if(== rec(+ tc 63392))(set! rec(+ tc 66624))($x11(u>= rec(+ tc 69632))(call-void\"rt_err_catch_depth\")(ret(nil))))(let((rp ptr(i64->ptr rec)))($x3 rp 0 saved_ct 8(fp-get)16(ptr->i64(alloca 8))24(sym-addr\"rt_bad_ret\"))(tc-store catch-top rec)(let((res val(call-rt\"rt_call_clo_vec\"clo args_vec)))(tc-store catch-top saved_ct)(ret res))))))(routine\"rt_w2p_apply1_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(fn val(load val sp 40))(arg val(load val sp 48)))(ret(call-clo fn arg))))");
}

/// Compact Wave 2 parallel work-stealing pool routines (part 2).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_2() {
  return xa_std_parse_lisp("(routine\"rt_w2p_actor_reclaim_heap\"((tc i64))-> nil(attrs noguard)(call-void\"rt_w2p_pool_reset_scratch\")(tc-store is-major 0)(if(==($x6(+ tc 69632)0)0)($x9(os(tc-load old-start)oe(tc-load old-end)alt_s(tc-load old-alt-start)alt_e(tc-load old-alt-end)rb(tc-load remset-buf)rc(tc-load remset-cap)ns(tc-load nursery-start)ne(tc-load nursery-end))(if(and(!= os 0)(u> oe os))(sys-void munmap os(- oe os)))(tc-store old-start 0)(tc-store old-end 0)(tc-store old-bump 0)(if(and(!= alt_s 0)(!= alt_s os)(!= alt_s ns)(u> alt_e alt_s))(sys-void munmap alt_s(- alt_e alt_s)))(tc-store old-alt-start 0)(tc-store old-alt-end 0)(if(and(!= rb 0)(> rc 0))(sys-void munmap rb(shl rc 3)))(tc-store remset-buf 0)(tc-store remset-count 0)(tc-store remset-cap 0)(if(and(!= ns 0)(u> ne ns)(u>(- ne ns)65536))($x9(nend(+ ns 65536))(sys-void munmap nend(- ne nend))(tc-store nursery-end nend)(tc-store nursery-size 65536)(hl-set nend)))(tc-store semi-size 65536))))");
}

/// Compact Wave 2 parallel work-stealing pool routines (part 3).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_3() {
  return xa_std_parse_lisp("(routine\"rt_w2p_actor_catch\"((msg val))-> nil(attrs noguard noreturn)(let*(($x2 tc(tc-load base)act(load i64(i64->ptr(+ tc 264))0)sv($x12 act($x6 act 96)0))(cur_msg val msg))($x45(+ tc 63392)0 0)($x45(+ tc 504)0 0)($x11(== sv 0)(call-void\"rt_write_cstr\"2(data\"rt_d_err_pfx\"))(call-void\"rt_write_cstr\"2 cur_msg)(call-void\"rt_write_cstr\"2(data\"rt_d_nl\"))(sys-void exit_group 1)(ret))($x45(+ tc 344)0(load i64(i64->ptr sv)0))($x45(+ tc 352)0(load i64(i64->ptr sv)8))($x45(+ tc 360)0(load i64(i64->ptr sv)16))($x45(+ tc 376)0(load i64(i64->ptr sv)24))($x45(+ tc 384)0(load i64(i64->ptr sv)32))($x45(+ tc 392)0(load i64(i64->ptr sv)40))(while(!=($x6(+ tc 69632)0)0)(call-void\"rt_sb_unlock_locks\"cur_msg)($x8(sb_ptr($x6(+ tc 69632)0)is_n($x6 sb_ptr 2376)in_sblim(tc-load sb-stack-limit)out_sblim($x6 sb_ptr 216)mw(val->i64 cur_msg)mobj(and mw -8)ns0(tc-load nursery-start)ne0(tc-load nursery-end)os0(tc-load old-start)oe0(tc-load old-end))($x11(and(!= in_sblim 0)(!= in_sblim out_sblim))(tc-store sb-stack-limit 0)(sys-void munmap(- in_sblim 131072)16777216))($x15(or(and(!= ns0 0)(u>= mobj ns0)(u< mobj ne0))(and(!= os0 0)(u>= mobj os0)(u< mobj oe0)))cur_msg(data\"rt_d_msg_user\"))($x13 is_n($x9(j0(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_job\"))0))($x12 j0(let(($x2 jn($x6 j0 8)nw(load-acq i64(i64->ptr(sym-addr\"rt_pool_nworkers\"))0))(done_p ptr(i64->ptr(sym-addr\"rt_pool_l0_done\"))))(xchg i64(i64->ptr j0)16 jn)(while(== 1 1)($x9(d(load-acq i64 done_p 0))(if(u>= d nw)(break))(sys-void futex(sym-addr\"rt_pool_l0_done\")128 d 0 0 0)))($x48(sym-addr\"rt_pool_l0_job\")0 0)($x9(out_a($x6 j0 40)mbytes($x6 j0 48)k 0)($x12 out_a(while(< k jn)($x9(e(loadx i64(i64->ptr out_a)k 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8))))(set! k(+ k 1))))($x12 mbytes(sys-void munmap j0 mbytes))))))($x9(j1(xchg i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0 0))($x12 j1(xchg i64(i64->ptr j1)16($x6 j1 8)))(while(== 1 1)($x9(h(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_helpers\"))0))(if(== h 0)(break))(sys-void futex(sym-addr\"rt_pool_l1_helpers\")128 h 0 0 0)))($x12 j1($x9(jn1($x6 j1 8)out_a($x6 j1 40)k 0)($x12 out_a(while(< k jn1)($x9(e(loadx i64(i64->ptr out_a)k 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8))))(set! k(+ k 1))))))))(call-void\"rt_w2p_pool_exit_steal\"sb_ptr)))(call-void\"rt_sb_unlock_locks\"cur_msg)(while(== 1 1)(let((node i64(load i64(i64->ptr(+ tc 400))0)))(if(== node 0)(break))($x45(+ tc 400)0(load i64(i64->ptr(+ node 33554424))0))(sys-void munmap node 33554432)))($x45(+ tc 280)0 0)($x45(+ tc 288)0 0)($x45(+ tc 296)0 0)($x45(+ tc 304)0 0)($x45(+ tc 480)0 0)($x45(+ tc 488)0 0)(let((sblim i64(tc-load sb-stack-limit)))(if(!= sblim 0)(progn(tc-store sb-stack-limit 0)(sys-void munmap(- sblim 131072)16777216))))(call-void\"rt_w2p_actor_reclaim_heap\"tc)(call-void\"rt_sb_longjmp\"(nil))(ret)))");
}

/// Compact Wave 2 parallel work-stealing pool routines (part 4).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_4() {
  return xa_std_parse_lisp("(routine\"rt_w2p_apply_list_entry\"nil ->(val)(let*(($x2 tc0(tc-load base)act(load i64(i64->ptr(+ tc0 264))0))(sv ptr(alloca 48)))($x3 sv 0($x6(+ tc0 344)0)8($x6(+ tc0 352)0)16($x6(+ tc0 360)0)24($x6(+ tc0 376)0)32($x6(+ tc0 384)0)40($x6(+ tc0 392)0))($x45 act 96(ptr->i64 sv))($x45(+ tc0 63392)0(sym-addr\"rt_w2p_actor_catch\"))(tc-store sandbox 0)(let*((fn val(load val(i64->ptr act)80))(amsg i64(load i64(i64->ptr act)88)))($x50 act 80(nil))(let((args val(nil)))(if(!= amsg 0)(let-mv((dec val)(ok i64))(call\"rt_wire_decode\"amsg)($x45 act 88 0)(call-void\"rt_w2p_msg_free\"amsg)(if(!= ok 0)(set! args dec))))(let((_ign val(call-rt\"rt_apply_list\"fn args)))($x8(tc1(tc-load base)act1($x6(+ tc1 264)0))($x45(+ tc1 63392)0 0)($x12 act1($x45 act1 96 0))(call-void\"rt_w2p_actor_reclaim_heap\"tc1))(ret(nil)))))))(routine\"rt_w2p_pmap_chunk_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(fn val(load val sp 40))(v val(load val sp 48))($x2 lo(sar(val->i64(load val sp 56))3)hi(sar(val->i64(load val sp 64))3)cnt(- hi lo))(out val(call\"rt_w2p_alloc_vec_nil\"cnt))(i i64 0))(while(< i cnt)(let*((el val(loadx val(i64->ptr(-(val->i64 v)5))(+ lo i)8 16))(res val(call-clo fn el))($x2 oobj(-(val->i64 out)5)ns(tc-load nursery-start)ne(tc-load nursery-end)))(if(and(u>= oobj ns)(u< oobj ne))(storex val(i64->ptr oobj)i 8 16 res)(call-void\"rt_rem_slot\"(+ oobj(+ 16(shl i 3)))(val->i64 res))))(set! i(+ i 1)))(ret out)))(routine\"rt_w2p_coll_elem\"((coll val)(idx i64))->(val)(let*(($x2 w(val->i64 coll)sub(and(load i64(i64->ptr(- w 5))0)248))(iv val(fix-word(shl idx 3))))($x14(== sub 104)(loadx val(i64->ptr(- w 5))idx 8 16))($x14(== sub 136)(call\"rt_b_i64_vec_ref\"coll iv))($x14(== sub 56)(call\"rt_b_f64_vec_ref\"coll iv))($x14(== sub 88)(call\"rt_b_f32_vec_ref\"coll iv))($x14(== sub 184)(call\"rt_b_i32_vec_ref\"coll iv))(ret(call\"rt_b_u8_vec_ref\"coll iv))))(routine\"rt_w2p_pfold_chunk_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(map_fn val(load val sp 40))(comb val(load val sp 48))(acc val(load val sp 56))(xs val(load val sp 64))($x2 lo(sar(val->i64(load val sp 72))3)hi(sar(val->i64(load val sp 80))3)sub($x42(val->i64 xs))i lo))($x11(and(== sub 104)(==($x6(-(val->i64 comb)4)8)(sym-addr\"rt_b_add\")))(while(< i hi)(let*((el val(loadx val(i64->ptr(-(val->i64 xs)5))i 8 16))(mv val(call-clo map_fn el))($x2 aw(val->i64 acc)mw(val->i64 mv)))($x13(and(or aw mw)7)(let-mv((sw i64)(ov b1))(add-ovf aw mw)(if ov($x10 acc(call-clo comb acc mv)acc(i64->val sw))))(set! acc(call-clo comb acc mv))))(set! i(+ i 1)))(ret acc))(if(== sub 104)(while(< i hi)(let*((el val(loadx val(i64->ptr(-(val->i64 xs)5))i 8 16))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(if(== sub 136)(while(< i hi)(let*((raw i64(loadx i64(i64->ptr(-(val->i64 xs)5))i 8 16))(el val(if(==(sar(shl raw 3)3)raw)(fix-word(shl raw 3))(call\"rt_i64_to_val\"raw)))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(if(== sub 248)(while(< i hi)(let*((el val(fix-word(shl($x5(i64->ptr(+(-(val->i64 xs)5)16))i)3)))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(if(== sub 184)(while(< i hi)(let*((el val(fix-word(shl(sext i64(loadx i32(i64->ptr(-(val->i64 xs)5))i 4 16))3)))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))(while(< i hi)(let*((el val(call\"rt_w2p_coll_elem\"xs i))(mv val(call-clo map_fn el)))(set! acc(call-clo comb acc mv)))(set! i(+ i 1)))))))(ret acc)))(routine\"rt_w2p_alloc_vec_nil\"((n i64))->(val)(if(or(< n 0)(> n 33554432))(progn(call-void\"rt_prim_oob\")(ret(nil))))(let*((totb i64(+ 16(* n 8)))(p i64(call\"rt_alloc\"totb))(pp ptr(i64->ptr p))(i i64 0))(store i64 pp 0(or(shl totb 8)104))(store i64 pp 8 n)(while(< i n)(storex val pp i 8 16(nil))(set! i(+ i 1)))(ret(i64->val(or p 5)))))");
}

/// Compact Wave 2 parallel work-stealing pool routines (part 5).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_5() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w2p_count_allowed_cpus",
      nullptr,
      al_sym("i64"),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("fd"),
          sexp(
            al_sym("sys"),
            al_sym("openat"),
            int64_t{-100},
            sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w2p_thread_status")),
            int64_t{0},
            int64_t{0}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("buf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{4096})),
            sexp(
              al_sym("$x2"),
              al_sym("nr"),
              sexp(
                al_sym("sys"),
                al_sym("read"),
                al_sym("fd"),
                sexp(al_sym("ptr->i64"), al_sym("buf")),
                int64_t{4096}
              ),
              al_sym("i"),
              int64_t{0}
            )
          ),
          sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
          sexp(
            al_sym("while"),
            sexp(al_sym("<="), sexp(al_sym("+"), al_sym("i"), int64_t{13}), al_sym("nr")),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("p"), al_sym("ptr"), sexp(al_sym("ptr+"), al_sym("buf"), al_sym("i")))),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(
                    al_sym("=="),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("p"), int64_t{0}),
                    int64_t{7812726516167831619LL}
                  ),
                  sexp(
                    al_sym("=="),
                    sexp(
                      al_sym("zext"),
                      al_sym("i64"),
                      sexp(al_sym("load"), al_sym("i32"), al_sym("p"), int64_t{8})
                    ),
                    int64_t{1684371311}
                  ),
                  sexp(al_sym("=="), sexp(al_sym("$x5"), al_sym("p"), int64_t{12}), int64_t{58})
                ),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("cnt"), al_sym("i64"), int64_t{0})),
                  sexp(al_sym("$x23"), al_sym("i"), int64_t{13}),
                  sexp(
                    al_sym("while"),
                    sexp(al_sym("<"), al_sym("i"), al_sym("nr")),
                    sexp(
                      al_sym("$x8"),
                      sexp(
                        al_sym("c"),
                        sexp(al_sym("$x5"), al_sym("buf"), al_sym("i")),
                        al_sym("lc"),
                        sexp(al_sym("or"), al_sym("c"), int64_t{32})
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(al_sym("=="), al_sym("c"), int64_t{10}),
                        sexp(al_sym("ret"), al_sym("cnt"))
                      ),
                      sexp(
                        al_sym("if"),
                        sexp(
                          al_sym("and"),
                          sexp(al_sym(">="), al_sym("c"), int64_t{48}),
                          sexp(al_sym("<="), al_sym("c"), int64_t{57})
                        ),
                        sexp(
                          al_sym("$x23"),
                          al_sym("cnt"),
                          sexp(al_sym("popcnt"), sexp(al_sym("-"), al_sym("c"), int64_t{48}))
                        ),
                        sexp(
                          al_sym("if"),
                          sexp(
                            al_sym("and"),
                            sexp(al_sym(">="), al_sym("lc"), int64_t{97}),
                            sexp(al_sym("<="), al_sym("lc"), int64_t{102})
                          ),
                          sexp(
                            al_sym("$x23"),
                            al_sym("cnt"),
                            sexp(al_sym("popcnt"), sexp(al_sym("-"), al_sym("lc"), int64_t{87}))
                          ),
                          sexp(
                            al_sym("if"),
                            sexp(
                              al_sym("and"),
                              sexp(al_sym("!="), al_sym("c"), int64_t{44}),
                              sexp(al_sym("!="), al_sym("c"), int64_t{9}),
                              sexp(al_sym("!="), al_sym("c"), int64_t{32})
                            ),
                            sexp(al_sym("ret"), int64_t{0})
                          )
                        )
                      ),
                      sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
                    )
                  ),
                  sexp(al_sym("ret"), int64_t{0})
                )
              )
            ),
            sexp(
              al_sym("while"),
              sexp(
                al_sym("and"),
                sexp(al_sym("<"), al_sym("i"), al_sym("nr")),
                sexp(al_sym("!="), sexp(al_sym("$x5"), al_sym("buf"), al_sym("i")), int64_t{10})
              ),
              sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          ),
          sexp(al_sym("ret"), int64_t{0})
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_count_online_cpus",
      nullptr,
      al_sym("i64"),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("fd"),
          sexp(
            al_sym("sys"),
            al_sym("openat"),
            int64_t{-100},
            sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w2p_cpu_online")),
            int64_t{0},
            int64_t{0}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("fd"), int64_t{0}),
          sexp(al_sym("ret"), int64_t{4})
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(al_sym("buf"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{128})),
            sexp(
              al_sym("nr"),
              al_sym("i64"),
              sexp(
                al_sym("sys"),
                al_sym("read"),
                al_sym("fd"),
                sexp(al_sym("ptr->i64"), al_sym("buf")),
                int64_t{127}
              )
            )
          ),
          sexp(al_sym("sys-void"), al_sym("close"), al_sym("fd")),
          sexp(
            al_sym("if"),
            sexp(al_sym("<="), al_sym("nr"), int64_t{0}),
            sexp(al_sym("ret"), int64_t{4})
          ),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("cnt"), int64_t{0}, al_sym("i"), int64_t{0}),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("i"), al_sym("nr")),
              sexp(
                al_sym("$x9"),
                sexp(al_sym("c"), sexp(al_sym("$x5"), al_sym("buf"), al_sym("i"))),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym(">="), al_sym("c"), int64_t{48}),
                    sexp(al_sym("<="), al_sym("c"), int64_t{57})
                  ),
                  sexp(
                    al_sym("$x9"),
                    sexp(al_sym("a"), int64_t{0}),
                    sexp(
                      al_sym("while"),
                      sexp(
                        al_sym("and"),
                        sexp(al_sym("<"), al_sym("i"), al_sym("nr")),
                        sexp(al_sym(">="), sexp(al_sym("$x5"), al_sym("buf"), al_sym("i")), int64_t{48}),
                        sexp(al_sym("<="), sexp(al_sym("$x5"), al_sym("buf"), al_sym("i")), int64_t{57})
                      ),
                      sexp(
                        al_sym("set!"),
                        al_sym("a"),
                        sexp(
                          al_sym("$x22"),
                          al_sym("a"),
                          int64_t{10},
                          sexp(al_sym("-"), sexp(al_sym("$x5"), al_sym("buf"), al_sym("i")), int64_t{48})
                        )
                      ),
                      sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
                    ),
                    sexp(
                      al_sym("if"),
                      sexp(
                        al_sym("and"),
                        sexp(al_sym("<"), al_sym("i"), al_sym("nr")),
                        sexp(al_sym("=="), sexp(al_sym("$x5"), al_sym("buf"), al_sym("i")), int64_t{45})
                      ),
                      sexp(
                        al_sym("let"),
                        sexp(sexp(al_sym("b"), al_sym("i64"), int64_t{0})),
                        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1})),
                        sexp(
                          al_sym("while"),
                          sexp(
                            al_sym("and"),
                            sexp(al_sym("<"), al_sym("i"), al_sym("nr")),
                            sexp(al_sym(">="), sexp(al_sym("$x5"), al_sym("buf"), al_sym("i")), int64_t{48}),
                            sexp(al_sym("<="), sexp(al_sym("$x5"), al_sym("buf"), al_sym("i")), int64_t{57})
                          ),
                          sexp(
                            al_sym("set!"),
                            al_sym("b"),
                            sexp(
                              al_sym("$x22"),
                              al_sym("b"),
                              int64_t{10},
                              sexp(al_sym("-"), sexp(al_sym("$x5"), al_sym("buf"), al_sym("i")), int64_t{48})
                            )
                          ),
                          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
                        ),
                        sexp(
                          al_sym("$x15"),
                          sexp(al_sym(">="), al_sym("b"), al_sym("a")),
                          al_sym("cnt"),
                          sexp(
                            al_sym("+"),
                            al_sym("cnt"),
                            sexp(al_sym("+"), sexp(al_sym("-"), al_sym("b"), al_sym("a")), int64_t{1})
                          )
                        )
                      ),
                      sexp(al_sym("set!"), al_sym("cnt"), sexp(al_sym("+"), al_sym("cnt"), int64_t{1}))
                    )
                  ),
                  sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
                )
              )
            ),
            sexp(
              al_sym("ret"),
              sexp(
                al_sym("if"),
                sexp(al_sym(">"), al_sym("cnt"), int64_t{0}),
                al_sym("cnt"),
                int64_t{4}
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_env_max_workers",
      nullptr,
      al_sym("i64"),
      sexp(
        al_sym("let-mv"),
        sexp(sexp(al_sym("vp"), al_sym("i64")), sexp(al_sym("vl"), al_sym("i64"))),
        sexp(
          al_sym("call"),
          "rt_w2p_env_get",
          sexp(al_sym("val->i64"), sexp(al_sym("data"), "rt_d_w2p_env_max_workers")),
          int64_t{23}
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), al_sym("vp"), int64_t{0}),
            sexp(al_sym("=="), al_sym("vl"), int64_t{0})
          ),
          sexp(al_sym("ret"), int64_t{-1})
        ),
        sexp(
          al_sym("$x9"),
          sexp(al_sym("acc"), int64_t{0}, al_sym("i"), int64_t{0}),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("vl")),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("ch"),
                sexp(
                  al_sym("zext"),
                  al_sym("i64"),
                  sexp(al_sym("load"), al_sym("i8"), sexp(al_sym("i64->ptr"), al_sym("vp")), al_sym("i"))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("<"), al_sym("ch"), int64_t{48}),
                  sexp(al_sym(">"), al_sym("ch"), int64_t{57})
                ),
                sexp(al_sym("ret"), int64_t{1})
              ),
              sexp(
                al_sym("$x9"),
                sexp(al_sym("d"), sexp(al_sym("-"), al_sym("ch"), int64_t{48})),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("or"),
                    sexp(al_sym("u>"), al_sym("acc"), int64_t{922337203685477580LL}),
                    sexp(
                      al_sym("and"),
                      sexp(al_sym("=="), al_sym("acc"), int64_t{922337203685477580LL}),
                      sexp(al_sym(">"), al_sym("d"), int64_t{7})
                    )
                  ),
                  sexp(al_sym("ret"), int64_t{1})
                ),
                sexp(
                  al_sym("set!"),
                  al_sym("acc"),
                  sexp(al_sym("+"), sexp(al_sym("*"), al_sym("acc"), int64_t{10}), al_sym("d"))
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("=="), al_sym("acc"), int64_t{0}),
            sexp(al_sym("ret"), int64_t{1})
          ),
          sexp(
            al_sym("ret"),
            sexp(
              al_sym("if"),
              sexp(al_sym(">"), al_sym("acc"), int64_t{1024}),
              int64_t{1024},
              al_sym("acc")
            )
          )
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_pool_worker_count",
      nullptr,
      al_sym("i64"),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("ncpu0"),
          sexp(al_sym("call"), "rt_w2p_count_allowed_cpus"),
          al_sym("ncpu"),
          sexp(
            al_sym("if"),
            sexp(al_sym("<="), al_sym("ncpu0"), int64_t{0}),
            sexp(al_sym("call"), "rt_w2p_count_online_cpus"),
            al_sym("ncpu0")
          ),
          al_sym("base"),
          sexp(al_sym("call"), "rt_w2p_pool_cap_of", al_sym("ncpu")),
          al_sym("env_tot"),
          sexp(al_sym("call"), "rt_w2p_env_max_workers")
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), al_sym("env_tot"), int64_t{1}),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("ecap"), sexp(al_sym("-"), al_sym("env_tot"), int64_t{1})),
            sexp(
              al_sym("ret"),
              sexp(
                al_sym("if"),
                sexp(al_sym("<"), al_sym("ecap"), al_sym("base")),
                al_sym("ecap"),
                al_sym("base")
              )
            )
          )
        ),
        sexp(al_sym("ret"), al_sym("base"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_pool_nursery_sz",
      nullptr,
      al_sym("->"),
      sexp(al_sym("i64"), al_sym("i64")),
      sexp(al_sym("attrs"), al_sym("noguard")),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("semi"),
          sexp(al_sym("call"), "rt_w2p_semi_sz"),
          al_sym("wsz"),
          sexp(
            al_sym("if"),
            sexp(al_sym("u>"), al_sym("semi"), int64_t{16777216}),
            int64_t{16777216},
            al_sym("semi")
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("u<"), al_sym("semi"), int64_t{16777216}),
          sexp(al_sym("ret"), al_sym("wsz"), int64_t{34})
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
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_opt_sbworker")),
                int64_t{0}
              ),
              int64_t{0}
            ),
            sexp(al_sym("!="), sexp(al_sym("call"), "rt_w1s_rlim_ge2", int64_t{-1}), int64_t{0})
          ),
          sexp(al_sym("ret"), al_sym("wsz"), int64_t{16418})
        ),
        sexp(al_sym("ret"), al_sym("wsz"), int64_t{34})
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_pool_alloc_scratch",
      nullptr,
      al_sym("i64"),
      sexp(
        al_sym("$x9"),
        sexp(al_sym("sc"), sexp(al_sym("call"), "rt_perm_alloc", int64_t{2688})),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("sc"), int64_t{0}),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("ssz0"), al_sym("i64")), sexp(al_sym("mfl0"), al_sym("i64"))),
          sexp(al_sym("call"), "rt_w2p_pool_nursery_sz"),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("ssz"),
              al_sym("ssz0"),
              al_sym("mfl"),
              al_sym("mfl0"),
              al_sym("ns"),
              sexp(
                al_sym("sys"),
                al_sym("mmap"),
                int64_t{0},
                al_sym("ssz"),
                int64_t{3},
                al_sym("mfl"),
                int64_t{-1},
                int64_t{0}
              )
            ),
            sexp(
              al_sym("$x11"),
              sexp(
                al_sym("and"),
                sexp(
                  al_sym("or"),
                  sexp(al_sym("<="), al_sym("ns"), int64_t{0}),
                  sexp(al_sym("u>"), al_sym("ns"), int64_t{-4096})
                ),
                sexp(al_sym("!="), al_sym("mfl"), int64_t{34})
              ),
              sexp(
                al_sym("$x10"),
                al_sym("ssz"),
                int64_t{16777216},
                al_sym("mfl"),
                int64_t{34},
                al_sym("ns"),
                sexp(
                  al_sym("sys"),
                  al_sym("mmap"),
                  int64_t{0},
                  al_sym("ssz"),
                  int64_t{3},
                  int64_t{34},
                  int64_t{-1},
                  int64_t{0}
                )
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("or"),
                sexp(al_sym("<="), al_sym("ns"), int64_t{0}),
                sexp(al_sym("u>"), al_sym("ns"), int64_t{-4096})
              ),
              sexp(al_sym("ret"), int64_t{0})
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("=="), al_sym("mfl"), int64_t{16418}),
              sexp(al_sym("call-void"), "rt_w1s_thp_hint", al_sym("ns"), al_sym("ssz"), int64_t{0})
            ),
            sexp(
              al_sym("$x9"),
              sexp(al_sym("os"), int64_t{0}, al_sym("oe"), int64_t{0}),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("mfl"), int64_t{16418}),
                sexp(
                  al_sym("$x8"),
                  sexp(
                    al_sym("osz"),
                    sexp(al_sym("shl"), al_sym("ssz"), int64_t{1}),
                    al_sym("om"),
                    sexp(
                      al_sym("sys"),
                      al_sym("mmap"),
                      int64_t{0},
                      al_sym("osz"),
                      int64_t{3},
                      int64_t{16418},
                      int64_t{-1},
                      int64_t{0}
                    )
                  ),
                  sexp(
                    al_sym("$x11"),
                    sexp(
                      al_sym("and"),
                      sexp(al_sym(">"), al_sym("om"), int64_t{0}),
                      sexp(al_sym("u<="), al_sym("om"), int64_t{-4096})
                    ),
                    sexp(
                      al_sym("$x10"),
                      al_sym("os"),
                      al_sym("om"),
                      al_sym("oe"),
                      sexp(al_sym("+"), al_sym("om"), al_sym("osz"))
                    )
                  )
                )
              ),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("sp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("sc")))),
                sexp(
                  al_sym("$x3"),
                  al_sym("sp"),
                  int64_t{0},
                  al_sym("ns"),
                  int64_t{8},
                  sexp(al_sym("+"), al_sym("ns"), al_sym("ssz")),
                  int64_t{16},
                  al_sym("ssz"),
                  int64_t{24},
                  al_sym("os"),
                  int64_t{32},
                  al_sym("oe"),
                  int64_t{40},
                  al_sym("os"),
                  int64_t{48},
                  int64_t{0},
                  int64_t{56},
                  int64_t{0},
                  int64_t{64},
                  al_sym("ssz"),
                  int64_t{72},
                  sexp(al_sym("+"), al_sym("sc"), int64_t{80})
                ),
                sexp(
                  al_sym("$x45"),
                  sexp(al_sym("+"), al_sym("sc"), int64_t{2128}),
                  int64_t{0},
                  int64_t{0}
                ),
                sexp(
                  al_sym("$x45"),
                  sexp(al_sym("+"), al_sym("sc"), int64_t{2136}),
                  int64_t{0},
                  int64_t{0}
                ),
                sexp(
                  al_sym("$x45"),
                  sexp(al_sym("+"), al_sym("sc"), int64_t{2144}),
                  int64_t{0},
                  int64_t{0}
                ),
                sexp(
                  al_sym("$x45"),
                  sexp(al_sym("+"), al_sym("sc"), int64_t{2152}),
                  int64_t{0},
                  int64_t{0}
                ),
                sexp(
                  al_sym("$x45"),
                  sexp(al_sym("+"), al_sym("sc"), int64_t{2672}),
                  int64_t{0},
                  int64_t{0}
                ),
                sexp(
                  al_sym("$x45"),
                  sexp(al_sym("+"), al_sym("sc"), int64_t{2680}),
                  int64_t{0},
                  int64_t{0}
                ),
                sexp(al_sym("ret"), al_sym("sc"))
              )
            )
          )
        )
      )
    )
  );
}

/// Compact Wave 2 parallel work-stealing pool routines (part 6).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_6() {
  return xa_std_parse_lisp("(routine\"rt_w2p_pool_reset_scratch\"nil -> nil(attrs noguard)(let*((tc i64(tc-load base))(sc ptr(i64->ptr(+ tc 69648))))($x12(load i64 sc 0)(call-void\"rt_w2p_sbin_release_all\"0)(progn($x3 sc 56 0 64 0)($x45(+ tc 69992)0 0)))($x12(load i64 sc 72)(progn(call-void\"rt_w1s_fut_weak_release_all\"tc 0)(call-void\"rt_w2p_fut_drain_dead\"tc)))($x3 sc 104 0 112 0 120 0 128 0 136 0 144 0)($x45(+ tc 73768)0 0))($x9(ns(tc-load nursery-start)ne(tc-load nursery-end)os(tc-load old-start))(hp-set ns)(hl-set ne)(tc-store old-bump os)(tc-store gc-bytes-live 0)(tc-store remset-count 0)(tc-store arena-depth 0)(tc-store arena-base 0)(tc-store mv-count 0)(tc-store mv-marker 0)(tc-store catch-top 0)(tc-store mv-roots 0(nil))(tc-store mv-roots 1(nil))(tc-store mv-roots 2(nil))(tc-store mv-roots 3(nil))(tc-store root-stash(nil))))");
}

/// Compact Wave 2 parallel work-stealing pool routines (sub-part 7.1).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_7_s1() {
  return xa_std_parse_lisp("let((sb ptr(i64->ptr save_buf)))($x3 sb 0(hp-get)8(hl-get)16(tc-load nursery-start)24(tc-load nursery-end)32(tc-load nursery-size)40(tc-load old-start)48(tc-load old-end)56(tc-load old-bump)64(tc-load old-alt-start)72(tc-load old-alt-end)80(tc-load semi-size)88(tc-load remset-buf)96(tc-load remset-count)104(tc-load remset-cap)112(tc-load arena-base)120(tc-load arena-depth)128(tc-load non-main))(store val sb 136(tc-load mv-roots 0))(store val sb 144(tc-load mv-roots 1))(store val sb 152(tc-load mv-roots 2))(store val sb 160(tc-load mv-roots 3))(store val sb 168(tc-load root-stash))($x3 sb 176(tc-load catch-top)184(tc-load mv-count)192(tc-load mv-marker)200 sc 208(tc-load sandbox)216(tc-load sb-stack-limit)224($x6(+ tc 69632)0)232(load i64(i64->ptr(+ tc 432))0)240(load i64(i64->ptr(+ tc 69648))0)248(load i64(i64->ptr(+ tc 69696))0)2304(load i64(i64->ptr(+ tc 69704))0)2312(load i64(i64->ptr(+ tc 69712))0)2320(load i64(i64->ptr(+ tc 69720))0)2328(load i64(i64->ptr(+ tc 69752))0)2336(load i64(i64->ptr(+ tc 69760))0)2344(load i64(i64->ptr(+ tc 69768))0)2352(load i64(i64->ptr(+ tc 69776))0)2360(load i64(i64->ptr(+ tc 69784))0)2368(load i64(i64->ptr(+ tc 69792))0)2376 is_nest 2384(tc-load arena-epoch)2904(load i64(i64->ptr(+ tc 73768))0))(progn($x3 sb 2936(tc-load gc-bytes-live)2944($x6(+ tc 69992)0)))(impl(apple($x3 sb 2912(load i64(i64->ptr(+ tc 73776))0)2920(load i64(i64->ptr(+ tc 73784))0)2928(load i64(i64->ptr(+ tc 73792))0))))(let((ad i64(tc-load arena-depth)))(if(> ad 0)($x9(cad(if(> ad 64)64 ad))(memcpy(i64->ptr(+ save_buf 256))(i64->ptr(+ tc 63424))(shl cad 5))(if(> cad 1)(memcpy(i64->ptr(+ save_buf 2392))(i64->ptr(+ tc 72192))(shl cad 3))))))(let((scp ptr(i64->ptr sc)))(hp-set(load i64 scp 0))(hl-set(load i64 scp 8))(tc-store nursery-start(load i64 scp 0))(tc-store nursery-end(load i64 scp 8))(tc-store nursery-size(load i64 scp 16))(tc-store old-start(load i64 scp 24))(tc-store old-end(load i64 scp 32))(tc-store old-bump(load i64 scp 40))(tc-store old-alt-start 0)(tc-store old-alt-end 0)(tc-store remset-buf(load i64 scp 48))(tc-store remset-count 0)(tc-store remset-cap(load i64 scp 56))(tc-store semi-size(load i64 scp 64))(tc-store arena-base 0)(tc-store arena-depth 0)(tc-store arena-epoch 0)(tc-store non-main 2)(tc-store sandbox 0)($x45(+ tc 69632)0 save_buf)($x45(+ tc 432)0 0)($x45(+ tc 69648)0 0)($x45(+ tc 69696)0 0)($x45(+ tc 69704)0 0)($x45(+ tc 69712)0 0)(progn($x45(+ tc 69992)0 0)(tc-store gc-bytes-live 0))($x45(+ tc 69720)0 0)($x45(+ tc 69752)0 0)($x45(+ tc 69760)0 0)($x45(+ tc 69768)0 0)($x45(+ tc 69776)0 0)($x45(+ tc 69784)0 0)($x45(+ tc 69792)0 0)($x45(+ tc 73768)0 0)(impl(apple($x45(+ tc 73776)0 0)($x45(+ tc 73784)0 0)($x45(+ tc 73792)0 0)))(tc-store catch-top 0)(tc-store mv-count 0)(tc-store mv-marker 0)(tc-store mv-roots 0(nil))(tc-store mv-roots 1(nil))(tc-store mv-roots 2(nil))(tc-store mv-roots 3(nil))(tc-store root-stash(nil)))");
}

/// Compact Wave 2 parallel work-stealing pool routines (part 7).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_7() {
  return al_list(
    al_append(sexp(
      al_sym("routine"),
      "rt_w2p_pool_enter_steal",
      sexp(sexp(al_sym("$x7"), al_sym("save_buf"), al_sym("is_nest"))),
      al_sym("->"),
      nullptr
    ), al_list(
      sexp(al_sym("attrs"), al_sym("noguard")),
      al_list(
        al_sym("$x9"),
        sexp(al_sym("sc"), int64_t{0}, al_sym("tc"), sexp(al_sym("tc-load"), al_sym("base"))),
        sexp(
          al_sym("$x13"),
          al_sym("is_nest"),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("sc0"),
              sexp(
                al_sym("load-acq"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_l0_scratch")),
                int64_t{0}
              )
            ),
            sexp(al_sym("set!"), al_sym("sc"), al_sym("sc0")),
            sexp(
              al_sym("$x11"),
              sexp(al_sym("=="), al_sym("sc"), int64_t{0}),
              sexp(al_sym("set!"), al_sym("sc"), sexp(al_sym("call"), "rt_w2p_pool_alloc_scratch")),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("sc"), int64_t{0}),
                sexp(
                  al_sym("call-void"),
                  "rt_fatal_str",
                  sexp(al_sym("data"), "rt_d_w2p_msg_clone_err")
                )
              ),
              sexp(
                al_sym("store-rel"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_l0_scratch")),
                int64_t{0},
                al_sym("sc")
              )
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("set!"),
              al_sym("sc"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{69640})),
                int64_t{0}
              )
            ),
            sexp(
              al_sym("$x11"),
              sexp(al_sym("=="), al_sym("sc"), int64_t{0}),
              sexp(al_sym("set!"), al_sym("sc"), sexp(al_sym("call"), "rt_w2p_pool_alloc_scratch")),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("sc"), int64_t{0}),
                sexp(
                  al_sym("call-void"),
                  "rt_fatal_str",
                  sexp(al_sym("data"), "rt_d_w2p_msg_clone_err")
                )
              ),
              sexp(
                al_sym("store"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{69640})),
                int64_t{0},
                al_sym("sc")
              )
            )
          )
        ),
        xa_air_rt_w2p_pool_g_7_s1()
      )
    ))
  );
}

/// Compact Wave 2 parallel work-stealing pool routines (part 8).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_8() {
  return xa_std_parse_lisp("(routine\"rt_w2p_pool_exit_steal\"((save_buf i64))-> nil(attrs noguard)(let*((sb ptr(i64->ptr save_buf))(sc i64(load i64 sb 200))(scp ptr(i64->ptr sc))(tc i64(tc-load base)))(if(!=(load i64(i64->ptr(+ tc 69648))0)0)(call-void\"rt_w2p_sbin_release_all\"1)(progn($x45(+ tc 69704)0 0)($x45(+ tc 69712)0 0)($x45(+ tc 69992)0 0)))($x11(!=(load i64(i64->ptr(+ tc 69720))0)0)(call-void\"rt_w1s_fut_weak_release_all\"tc 0)(call-void\"rt_w2p_fut_drain_dead\"tc)(call-void\"rt_w1s_fut_weak_unmap_tab\"tc))($x3 scp 0(tc-load nursery-start)8(tc-load nursery-end)16(tc-load nursery-size)24(tc-load old-start)32(tc-load old-end)40(tc-load old-start)48(tc-load remset-buf)56(tc-load remset-cap)64(tc-load semi-size))($x9(sa(tc-load old-alt-start)se(tc-load old-alt-end))(if(and(!= sa 0)(u> se sa)(!= sa(tc-load nursery-start))(!= sa(tc-load old-start)))(sys-void munmap sa(- se sa))))(hp-set(load i64 sb 0))(hl-set(load i64 sb 8))(tc-store nursery-start(load i64 sb 16))(tc-store nursery-end(load i64 sb 24))(tc-store nursery-size(load i64 sb 32))(tc-store old-start(load i64 sb 40))(tc-store old-end(load i64 sb 48))(tc-store old-bump(load i64 sb 56))(tc-store old-alt-start(load i64 sb 64))(tc-store old-alt-end(load i64 sb 72))(tc-store semi-size(load i64 sb 80))(tc-store remset-buf(load i64 sb 88))(tc-store remset-count(load i64 sb 96))(tc-store remset-cap(load i64 sb 104))(tc-store arena-base(load i64 sb 112))(tc-store arena-epoch(load i64 sb 2384))($x9(ad(load i64 sb 120))(tc-store arena-depth ad)(if(> ad 0)($x9(cad(if(> ad 64)64 ad))(memcpy(i64->ptr(+ tc 63424))(i64->ptr(+ save_buf 256))(shl cad 5))(if(> cad 1)(memcpy(i64->ptr(+ tc 72192))(i64->ptr(+ save_buf 2392))(shl cad 3))))))(tc-store non-main(load i64 sb 128))(tc-store mv-roots 0(load val sb 136))(tc-store mv-roots 1(load val sb 144))(tc-store mv-roots 2(load val sb 152))(tc-store mv-roots 3(load val sb 160))(tc-store root-stash(load val sb 168))(tc-store catch-top(load i64 sb 176))(tc-store mv-count(load i64 sb 184))(tc-store mv-marker(load i64 sb 192))(tc-store sandbox(load i64 sb 208))(tc-store sb-stack-limit(load i64 sb 216))($x45(+ tc 69632)0(load i64 sb 224))($x45(+ tc 432)0(load i64 sb 232))($x45(+ tc 69648)0(load i64 sb 240))($x45(+ tc 69696)0(load i64 sb 248))($x45(+ tc 69704)0(load i64 sb 2304))($x45(+ tc 69712)0(load i64 sb 2312))($x45(+ tc 69720)0(load i64 sb 2320))($x45(+ tc 69752)0(load i64 sb 2328))($x45(+ tc 69760)0(load i64 sb 2336))($x45(+ tc 69768)0(load i64 sb 2344))($x45(+ tc 69776)0(load i64 sb 2352))($x45(+ tc 69784)0(load i64 sb 2360))($x45(+ tc 69792)0(load i64 sb 2368))($x45(+ tc 73768)0(load i64 sb 2904))(progn(tc-store gc-bytes-live(load i64 sb 2936))($x45(+ tc 69992)0(load i64 sb 2944)))(impl(apple($x45(+ tc 73776)0(load i64 sb 2912))($x45(+ tc 73784)0(load i64 sb 2920))($x45(+ tc 73792)0(load i64 sb 2928))))))(routine\"rt_w2p_pool_enc_out\"((v val))->(i64)(let((w i64(val->i64 v)))(if(or(==(and w 7)0)(== w 7))(ret w))(let-mv((m i64)(st i64))(call\"rt_w2p_xfer_pack\"v)(if(== m 0)(call-void\"rt_w2p_xfer_raise\"st))(ret(or m 1)))))(routine\"rt_w2p_pool_dec_out\"(($x7 enc keep))->(val)($x14(or(==(and enc 7)0)(== enc 7))(i64->val enc))(let*((msg i64(and enc -8))(v val(call\"rt_w2p_xfer_unpack\"msg)))($x13 keep(call-void\"rt_w2p_msg_free\"msg))(ret v)))");
}

/// Compact Wave 2 parallel work-stealing pool routines (part 9).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_9() {
  return xa_std_parse_lisp("(routine\"rt_w2p_pool_check_traps\"(($x7 out_arr n free_job job lock_addr))-> nil($x9(i 0 found -1)(while(< i n)($x9(e(load-acq i64(i64->ptr(+ out_arr(shl i 3)))0))($x11(==(and e 7)3)(set! found i)(break)))(set! i(+ i 1)))(if(< found 0)(ret))($x9(err_enc(loadx i64(i64->ptr out_arr)found 8 0)j 0)(while(< j n)(if(!= j found)($x9(e(loadx i64(i64->ptr out_arr)j 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8)))))(set! j(+ j 1)))($x12 free_job(sys-void munmap job(load i64(i64->ptr job)48)))($x12 lock_addr(progn(call-void\"rt_w2p_tc_lock_clr\"12)(call-void\"rt_spin_unlock\"lock_addr)))($x9(one(ptr->i64(alloca 8))tcr(tc-load base))($x45 one 0 err_enc)($x45(+ tcr 69656)0 0)($x45(+ tcr 69664)0 0)($x45(+ tcr 69672)0 one)($x45(+ tcr 69680)0 1)($x45(+ tcr 69688)0 0))(let*((err_msg val(call\"rt_w2p_pool_dec_out\"err_enc 0))(_clr i64(call\"rt_w2p_pool_rec_clear\"))(emsg val(if(==(and(val->i64 err_msg)7)2)err_msg(call\"rt_b_format_sexp\"err_msg)))(av ptr(alloca 8)))(store val av 0 emsg)(call-void\"rt_b_error\"1 av)))))(routine\"rt_w2p_pfold_take_err\"(($x7 res_arr errj nchunks mbytes job))->(val)($x9(err_enc(loadx i64(i64->ptr res_arr)errj 8 0)j(+ errj 1))(storex i64(i64->ptr res_arr)errj 8 0 0)(while(< j nchunks)($x9(e(loadx i64(i64->ptr res_arr)j 8 0))(if(or(==(and e 7)1)(==(and e 7)3))(call-void\"rt_w2p_msg_free\"(and e -8)))(storex i64(i64->ptr res_arr)j 8 0 0))(set! j(+ j 1)))($x12 mbytes(sys-void munmap job mbytes))($x9(one(ptr->i64(alloca 8))tcr(tc-load base))($x45 one 0 err_enc)($x45(+ tcr 69656)0 0)($x45(+ tcr 69664)0 0)($x45(+ tcr 69672)0 one)($x45(+ tcr 69680)0 1)($x45(+ tcr 69688)0 0))(let*((err_msg val(call\"rt_w2p_pool_dec_out\"err_enc 0))(_clr i64(call\"rt_w2p_pool_rec_clear\")))(ret err_msg))))(routine\"rt_w2p_pool_rec_clear\"nil i64(let((tc i64(tc-load base)))($x45(+ tc 69656)0 0)($x45(+ tc 69664)0 0)($x45(+ tc 69672)0 0)($x45(+ tc 69680)0 0)($x45(+ tc 69688)0 0)(ret 0)))(routine\"rt_w2p_pool_prep_job\"(($x7 kind n lock_to_unlk))i64($x9(j 0 in_a 0 out_a 0 mbytes 0)(if(<= n 126)(progn($x10 j(sym-addr\"rt_pool_l0_inline_job\")in_a(+ j 64)out_a(+ j 1088)))(progn($x11(u> n 1048576)($x12 lock_to_unlk(progn(call-void\"rt_w2p_tc_lock_clr\"4)(call-void\"rt_spin_unlock\"lock_to_unlk)))(call-void\"rt_prim_oob\")(ret 0))($x10 mbytes(and(+(shl n 4)4159)-4096)j(sys mmap 0 mbytes 3 34 -1 0))($x11(or(<= j 0)(u> j -4096))($x12 lock_to_unlk(progn(call-void\"rt_w2p_tc_lock_clr\"4)(call-void\"rt_spin_unlock\"lock_to_unlk)))(call-void\"rt_fatal_str\"(data\"rt_d_w2p_msg_clone_err\"))(ret 0))($x10 in_a(+ j 64)out_a(+ in_a(shl n 3)))))(let((jp ptr(i64->ptr j)))($x3 jp 0 kind 8 n 16 0 24 0 32 in_a 40 out_a 48 mbytes)(store val jp 56(nil))(memset(i64->ptr out_a)(trunc i8 0)(shl n 3))(ret j))))(routine\"rt_w2p_pool_enc_entry\"nil ->(val)(let*((self val(clo-self))(sp ptr(i64->ptr(-(val->i64 self)4)))(payload val(load val sp 40))(is_err i64(sar(val->i64(load val sp 48))3))(enc_box val(load val sp 56))(enc i64 0))(if(== is_err 0)(set! enc(call\"rt_w2p_pool_enc_out\"payload))(let-mv((e i64)(eok i64))(call\"rt_w2p_pool_try_enc\"payload 1)(set! enc e)))($x45(-(val->i64 enc_box)5)16 enc)(ret(true))))(routine\"rt_w2p_is_ok_sym\"((x val))i64(let((w i64(val->i64 x)))(if(!=(and w 7)3)(ret 0))(let*((sn val(load val(i64->ptr(- w 3))8))(sw i64(val->i64 sn)))(if(!=(and sw 7)2)(ret 0))(let((sp ptr(i64->ptr(- sw 2))))(if(!=(load i64 sp 8)2)(ret 0))(ret(select(==(zext i64(load i16 sp 16))27503)1 0))))))(routine\"rt_w2p_pool_try_enc_opt\"((payload val)($x7 is_err allow_small))->(i64 i64)($x13 is_err($x9(pw(val->i64 payload))(if(or(==(and pw 7)0)(== pw 7))(ret pw 1))))(let-mv((msg i64)(st i64))(call\"rt_w2p_xfer_pack_opt\"payload allow_small)($x12 msg(ret(or msg(if(== is_err 0)1 3))1))(if(== st 2)(ret 3 0))(let((why val(call\"rt_w2p_xfer_fail_msg\"st)))(let-mv((fmsg i64)(fst i64))(call\"rt_w2p_xfer_pack_opt\"why allow_small)(ret(or fmsg 3)0)))))(routine\"rt_w2p_pool_try_enc\"((payload val)(is_err i64))->(i64 i64)(tailcall\"rt_w2p_pool_try_enc_opt\"payload is_err 0))");
}

/// Compact Wave 2 parallel work-stealing pool routines (part 10).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_10() {
  return xa_std_parse_lisp("(routine\"rt_pool_exec_task\"(($x7 job idx))-> nil(let*((jp ptr(i64->ptr job))($x2 kind(load i64 jp 0)in_a(load i64 jp 32))(wclo val(nil)))(if(== kind 5)($x9(msg(loadx i64(i64->ptr in_a)idx 8 0))($x12 msg($x9(dst(loadx i64(i64->ptr(load i64 jp 40))idx 8 0)n(load i64(i64->ptr msg)32))(memcpy(i64->ptr dst)(i64->ptr(+ msg 48))n)(call\"rt_w2p_xf_reloc_range\"dst n)))(ret)))($x13 kind(let((fn val(load val jp 56))(el val(loadx val(i64->ptr in_a)idx 8 0)))(set! wclo(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_apply1_entry\")0 2(nil)))($x50(-(val->i64 wclo)4)40 fn)($x50(-(val->i64 wclo)4)48 el))(if(== kind 1)(set! wclo(loadx val(i64->ptr in_a)idx 8 0))(if(== kind 3)(let*(($x2 bounds(loadx i64(i64->ptr in_a)idx 8 0)lo(shr bounds 32)hi(and bounds 4294967295))(fn val(load val jp 56))(vv val(load val jp 24)))(set! wclo(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_pmap_chunk_entry\")0 4(nil)))($x50(-(val->i64 wclo)4)40 fn)($x50(-(val->i64 wclo)4)48 vv)($x50(-(val->i64 wclo)4)56(fix-word(shl lo 3)))($x50(-(val->i64 wclo)4)64(fix-word(shl hi 3))))(let*(($x2 bounds(loadx i64(i64->ptr in_a)idx 8 0)lo(shr bounds 32)hi(and bounds 4294967295))(mfn val(load val jp 56))(ctxp ptr(i64->ptr(load i64 jp 24)))(xs val(load val ctxp 0))(comb val(load val ctxp 8))(init_v val(load val ctxp 16)))(set! wclo(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_pfold_chunk_entry\")0 6(nil)))($x50(-(val->i64 wclo)4)40 mfn)($x50(-(val->i64 wclo)4)48 comb)($x50(-(val->i64 wclo)4)56 init_v)($x50(-(val->i64 wclo)4)64 xs)($x50(-(val->i64 wclo)4)72(fix-word(shl lo 3)))($x50(-(val->i64 wclo)4)80(fix-word(shl hi 3)))))))(let*((res val(call-rt\"rt_b_xa_try\"wclo))(rp ptr(i64->ptr(-(val->i64 res)5)))(tag val(load val rp 16))(payload val(load val rp 24))($x2 is_err(if(!=(call\"rt_w2p_is_ok_sym\"tag)0)0 1)pw(val->i64 payload)))(if(and(== is_err 0)(or(==(and pw 7)0)(== pw 7)))($x9(out_a(load i64(i64->ptr job)40))($x48(+ out_a(shl idx 3))0 pw)(call-void\"rt_w2p_pool_reset_scratch\"))(let-mv((enc i64)(eok i64))(call\"rt_w2p_pool_try_enc_opt\"payload is_err 1)($x9(out_a(load i64(i64->ptr job)40))($x48(+ out_a(shl idx 3))0 enc))(call-void\"rt_w2p_pool_reset_scratch\"))))))(routine\"rt_w2p_fut_release_blk\"((blk i64))-> nil(attrs noguard)(if(<= blk 2)(ret))(let((old i64(xadd i64(i64->ptr(+ blk 56))0 -1)))(if(== old 1)(let((enc i64(load-acq i64(i64->ptr(+ blk 40))0)))(if(and(!=(and enc 7)0)(!= enc 7))(call-void\"rt_w2p_msg_free\"(and enc -8)))($x3(i64->ptr blk)8(if(==(arch-id)1)16384 4096)16 0)(call-void\"rt_w2p_msg_free\"blk)))))(routine\"rt_w2p_fut_build_clo\"(($x7 blk clear_env_first))->(val)(let*((bp ptr(i64->ptr blk))(env_msg i64($x12 clear_env_first(xchg i64 bp 32 0)(load i64 bp 32)))(env_lst val(nil)))($x12 env_msg(let((ev val(call\"rt_w2p_xfer_unpack\"env_msg)))($x13 clear_env_first($x45 blk 32 0))(call-void\"rt_w2p_msg_free\"env_msg)(set! env_lst ev)))(let*((bp2 ptr(i64->ptr blk))($x2 fn_p(load i64 bp2 8)ar(load i64 bp2 16)nenv(load i64 bp2 24))(sv val(if(==(and(val->i64 env_lst)7)1)(load val(i64->ptr(-(val->i64 env_lst)1))8)(nil)))(clo val(call\"rt_alloc_clo\"fn_p ar nenv sv))(cur val(if(==(and(val->i64 env_lst)7)1)(load val(i64->ptr(-(val->i64 env_lst)1))16)(nil)))(i i64 0))(while(< i nenv)(if(==(and(val->i64 cur)7)1)(let((ev val(load val(i64->ptr(-(val->i64 cur)1))8))(nx val(load val(i64->ptr(-(val->i64 cur)1))16)))(call-void\"rt_rem_slot\"(+(-(val->i64 clo)4)(+ 40(* i 8)))(val->i64 ev))(set! cur nx)))(set! i(+ i 1)))(ret clo))))(routine\"rt_w2p_fut_run_entry\"nil ->(val)(let*((self val(clo-self))(blk i64(val->i64(load val(i64->ptr(-(val->i64 self)4))40)))(clo val(call\"rt_w2p_fut_build_clo\"blk 0)))(ret(call-rt\"rt_call_clo\"clo 0 0))))(routine\"rt_pool_exec_future\"((blk i64))->(val)(let((wclo val(call\"rt_alloc_clo\"(sym-addr\"rt_w2p_fut_run_entry\")0 1(nil))))($x50(-(val->i64 wclo)4)40(i64->val blk))(let*((res val(call\"rt_w2p_try_fresh_arena\"wclo))(left i64(xchg i64(i64->ptr blk)32 0)))(if(!= left 0)(call-void\"rt_w2p_msg_free\"left))(let*((rp ptr(i64->ptr(-(val->i64 res)5)))(tag val(load val rp 16))(payload val(load val rp 24))(is_err i64(if(!=(call\"rt_w2p_is_ok_sym\"tag)0)0 1)))(let-mv((enc i64)(eok i64))(call\"rt_w2p_pool_try_enc\"payload is_err)(if(and(== is_err 0)(!= eok 0))(progn($x48 blk 40 enc)($x48 blk 0 2)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))(progn($x48 blk 40 enc)($x48 blk 0 3)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))))))))");
}

/// Compact Wave 2 parallel work-stealing pool routines (part 11).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_11() {
  return xa_std_parse_lisp("(routine\"rt_w2p_exec_future_inline_try\"(($x7 blk prev_blk))->(val)(let*((clo val(call\"rt_w2p_fut_build_clo\"blk 0))(payload val(call\"rt_call_clo_task\"clo 0 0)))(let-mv((enc i64)(eok i64))(call\"rt_w2p_pool_try_enc\"payload 0)($x45(+(tc-load base)69696)0 prev_blk)($x45 blk 72 0)(if(!= eok 0)(progn($x48 blk 40 enc)($x48 blk 0 2)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))(progn($x48 blk 40 enc)($x48 blk 0 3)(sys-void futex blk 129 2147483647 0 0 0)(call-void\"rt_w2p_fut_release_blk\"blk)(ret payload))))))(routine\"rt_pool_worker_entry\"((arg i64))-> nil(attrs noguard)($x9(l0_gen_seen 0 trim_gen(if(!=(tc-load old-start)0)0 -1))(while(== 1 1)(impl(static(progn))(linux($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_stop\"))0)(break)))(android($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_stop\"))0)(break)))(apple($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_stop\"))0)(break))))($x9(l0_gen(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_gen\"))0)did_work 0)(if(!= l0_gen l0_gen_seen)($x9(j0(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_job\"))0))(set! l0_gen_seen l0_gen)($x12 j0($x9(jn($x6 j0 8))(while(== 1 1)($x9(idx(xadd i64(i64->ptr j0)16 1))(if(u>= idx jn)(break))(call-void\"rt_pool_exec_task\"j0 idx)(set! did_work 1)))(let*((done_p ptr(i64->ptr(sym-addr\"rt_pool_l0_done\")))(prev i64(xadd i64 done_p 0 1)))(if(u>=(+ prev 1)(load-acq i64(i64->ptr(sym-addr\"rt_pool_nworkers\"))0))(sys-void futex(sym-addr\"rt_pool_l0_done\")129 2147483647 0 0 0)))))))($x9(j1(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0))($x12 j1(progn(xadd i64(i64->ptr(sym-addr\"rt_pool_l1_helpers\"))0 1)($x9(j1b(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0))($x12 j1b($x9(jn1($x6 j1b 8))(while(== 1 1)($x9(idx(xadd i64(i64->ptr j1b)16 1))(if(u>= idx jn1)(break))(call-void\"rt_pool_exec_task\"j1b idx)(set! did_work 1)($x9(p1(xadd i64(i64->ptr(sym-addr\"rt_pool_l1_done\"))0 1))(if(u>=(+ p1 1)jn1)(sys-void futex(sym-addr\"rt_pool_l1_done\")129 2147483647 0 0 0))))))))($x9(hp(xadd i64(i64->ptr(sym-addr\"rt_pool_l1_helpers\"))0 -1))(if(== hp 1)(sys-void futex(sym-addr\"rt_pool_l1_helpers\")129 2147483647 0 0 0))))))($x9(ring(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_ring\"))0))($x12 ring($x9(hd(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_head\"))0)tl(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_tail\"))0))(if(!= hd tl)($x9(flk(sym-addr\"rt_pool_fut_lock\")blk 0)(call-void\"rt_spin_lock\"flk)(call-void\"rt_w2p_tc_lock_set\"32)($x9(hd2($x6(sym-addr\"rt_pool_fut_head\")0)tl2($x6(sym-addr\"rt_pool_fut_tail\")0))($x11(!= hd2 tl2)(set! blk(loadx i64(i64->ptr ring)(and hd2 255)8 0))($x48(sym-addr\"rt_pool_fut_head\")0(+ hd2 1))))(call-void\"rt_w2p_tc_lock_clr\"32)(call-void\"rt_spin_unlock\"flk)(if(!= blk 0)(let-mv((old i64)(ok b1))(cas i64(i64->ptr blk)0 0 1)(if ok(progn(call\"rt_pool_exec_future\"blk)(call-void\"rt_w2p_pool_reset_scratch\")(set! did_work 1))(call-void\"rt_w2p_fut_release_blk\"blk)))))))))($x13 did_work($x9(sp 0 got_w 0)(while(< sp 256)($x11(!=(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_gen\"))0)l0_gen_seen)(set! got_w 1)(break))($x12(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0)(progn(set! got_w 1)(break)))($x9(r2(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_ring\"))0))($x11(and(!= r2 0)(!=(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_head\"))0)(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_tail\"))0)))(set! got_w 1)(break)))(spin-hint)(set! sp(+ sp 1)))($x13 got_w($x9(ws2(load-acq i64(i64->ptr(sym-addr\"rt_pool_wake_seq\"))0))(if(and(==(load-acq i64(i64->ptr(sym-addr\"rt_pool_l0_gen\"))0)l0_gen_seen)(==(load-acq i64(i64->ptr(sym-addr\"rt_pool_l1_job\"))0)0))($x9(r3(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_ring\"))0))($x15(or(== r3 0)(==(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_head\"))0)(load-acq i64(i64->ptr(sym-addr\"rt_pool_fut_tail\"))0)))trim_gen(call\"rt_w2p_pool_park\"ws2 trim_gen l0_gen_seen))))))))))(call-void\"rt_w2p_poa_drop\"(+(tc-load base)69952))))");
}

/// Compact Wave 2 parallel work-stealing pool routines (part 12).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_12() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w2p_pool_park",
      sexp(sexp(al_sym("$x7"), al_sym("ws2"), al_sym("trim_gen"), al_sym("gen"))),
      al_sym("i64"),
      sexp(
        al_sym("$x11"),
        sexp(
          al_sym("and"),
          sexp(al_sym(">="), al_sym("trim_gen"), int64_t{0}),
          sexp(al_sym("!="), al_sym("trim_gen"), al_sym("gen"))
        ),
        sexp(
          al_sym("$x12"),
          sexp(al_sym("call"), "rt_w2p_pool_park_grace", al_sym("ws2")),
          sexp(
            al_sym("ret"),
            sexp(al_sym("call"), "rt_w2p_pool_park_trim", al_sym("trim_gen"), al_sym("gen"))
          )
        ),
        sexp(al_sym("ret"), al_sym("trim_gen"))
      ),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("static"),
          sexp(
            al_sym("sys-void"),
            al_sym("futex"),
            sexp(al_sym("sym-addr"), "rt_pool_wake_seq"),
            int64_t{128},
            al_sym("ws2"),
            int64_t{0},
            int64_t{0},
            int64_t{0}
          )
        ),
        sexp(
          al_sym("linux"),
          sexp(
            al_sym("$x13"),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_stop")),
              int64_t{0}
            ),
            sexp(
              al_sym("sys-void"),
              al_sym("futex"),
              sexp(al_sym("sym-addr"), "rt_pool_wake_seq"),
              int64_t{128},
              al_sym("ws2"),
              int64_t{0},
              int64_t{0},
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("android"),
          sexp(
            al_sym("$x13"),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_stop")),
              int64_t{0}
            ),
            sexp(
              al_sym("sys-void"),
              al_sym("futex"),
              sexp(al_sym("sym-addr"), "rt_pool_wake_seq"),
              int64_t{128},
              al_sym("ws2"),
              int64_t{0},
              int64_t{0},
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("apple"),
          sexp(
            al_sym("$x13"),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_stop")),
              int64_t{0}
            ),
            sexp(
              al_sym("sys-void"),
              al_sym("futex"),
              sexp(al_sym("sym-addr"), "rt_pool_wake_seq"),
              int64_t{128},
              al_sym("ws2"),
              int64_t{0},
              int64_t{0},
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("sys-void"),
            al_sym("futex"),
            sexp(al_sym("sym-addr"), "rt_pool_wake_seq"),
            int64_t{128},
            al_sym("ws2"),
            int64_t{0},
            int64_t{0},
            int64_t{0}
          )
        )
      ),
      sexp(al_sym("ret"), al_sym("trim_gen"))
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_pool_park_grace",
      sexp(sexp(al_sym("ws"), al_sym("i64"))),
      al_sym("i64"),
      sexp(
        al_sym("impl"),
        sexp(
          al_sym("static"),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("ts"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{16}))),
            sexp(al_sym("$x3"), al_sym("ts"), int64_t{0}, int64_t{0}, int64_t{8}, int64_t{50000000}),
            sexp(
              al_sym("ret"),
              sexp(
                al_sym("select"),
                sexp(
                  al_sym("=="),
                  sexp(
                    al_sym("sys"),
                    al_sym("futex"),
                    sexp(al_sym("sym-addr"), "rt_pool_wake_seq"),
                    int64_t{128},
                    al_sym("ws"),
                    sexp(al_sym("ptr->i64"), al_sym("ts")),
                    int64_t{0},
                    int64_t{0}
                  ),
                  int64_t{-110}
                ),
                int64_t{1},
                int64_t{0}
              )
            )
          )
        ),
        sexp(al_sym("portable"), sexp(al_sym("ret"), int64_t{1}))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_pool_init_abort",
      sexp(sexp(al_sym("$x7"), al_sym("spawned"), al_sym("plk"))),
      al_sym("->"),
      nullptr,
      sexp(al_sym("attrs"), al_sym("noguard"), al_sym("noreturn")),
      sexp(
        al_sym("$x48"),
        sexp(al_sym("sym-addr"), "rt_pool_nworkers"),
        int64_t{0},
        al_sym("spawned")
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym(">"), al_sym("spawned"), int64_t{0}),
        sexp(
          al_sym("$x48"),
          sexp(al_sym("sym-addr"), "rt_pool_inited"),
          int64_t{0},
          sexp(al_sym("$x20"), int64_t{1}, al_sym("spawned"), int64_t{8})
        )
      ),
      sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("plk")),
      sexp(al_sym("tailcall"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_clone_err"))
    )
  );
}

/// Compact Wave 2 parallel work-stealing pool routines (part 13).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_13() {
  return sexp(sexp(al_sym("routine"), "rt_pool_ensure_init", nullptr, al_sym("->"), nullptr, sexp(
    al_sym("if"),
    sexp(
      al_sym("!="),
      sexp(
        al_sym("load-acq"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_inited")),
        int64_t{0}
      ),
      int64_t{0}
    ),
    sexp(al_sym("ret"))
  ), sexp(al_sym("$x9"), sexp(al_sym("plk"), sexp(al_sym("sym-addr"), "rt_pool_lock")), sexp(al_sym("call-void"), "rt_spin_lock", al_sym("plk")), sexp(
    al_sym("$x11"),
    sexp(
      al_sym("!="),
      sexp(
        al_sym("load-acq"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_inited")),
        int64_t{0}
      ),
      int64_t{0}
    ),
    sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("plk")),
    sexp(al_sym("ret"))
  ), sexp(al_sym("let-mv"), sexp(sexp(al_sym("wsz0"), al_sym("i64")), sexp(al_sym("mfl0"), al_sym("i64"))), sexp(al_sym("call"), "rt_w2p_pool_nursery_sz"), sexp(al_sym("$x8"), sexp(
    al_sym("cap"),
    sexp(al_sym("call"), "rt_w2p_pool_worker_count"),
    al_sym("nw"),
    sexp(
      al_sym("if"),
      sexp(al_sym(">"), al_sym("cap"), int64_t{7}),
      int64_t{7},
      al_sym("cap")
    ),
    al_sym("nid"),
    sexp(
      al_sym("load-acq"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_node_id")),
      int64_t{0}
    ),
    al_sym("descs"),
    sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{280})),
    al_sym("i"),
    int64_t{0}
  ), sexp(
    al_sym("$x11"),
    sexp(al_sym("<="), al_sym("cap"), int64_t{0}),
    sexp(
      al_sym("$x48"),
      sexp(al_sym("sym-addr"), "rt_pool_nworkers"),
      int64_t{0},
      int64_t{0}
    ),
    sexp(al_sym("$x48"), sexp(al_sym("sym-addr"), "rt_pool_inited"), int64_t{0}, int64_t{1}),
    sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("plk")),
    sexp(al_sym("ret"))
  ), sexp(
    al_sym("$x48"),
    sexp(al_sym("sym-addr"), "rt_pool_nworkers"),
    int64_t{0},
    al_sym("nw")
  ), sexp(al_sym("while"), sexp(al_sym("<"), al_sym("i"), al_sym("nw")), sexp(
    al_sym("$x9"),
    sexp(
      al_sym("blk"),
      sexp(
        al_sym("sys"),
        al_sym("mmap"),
        int64_t{0},
        int64_t{2228224},
        int64_t{3},
        int64_t{34},
        int64_t{-1},
        int64_t{0}
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym("<="), al_sym("blk"), int64_t{0}),
        sexp(al_sym("u>"), al_sym("blk"), int64_t{-4096})
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("k"), al_sym("i64"), int64_t{0})),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("k"), al_sym("i")),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("dp"),
                al_sym("ptr"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("+"), al_sym("descs"), sexp(al_sym("*"), al_sym("k"), int64_t{40}))
                )
              ),
              sexp(
                al_sym("$x2"),
                al_sym("kb"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{0}),
                al_sym("kn"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{8}),
                al_sym("kw"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{16}),
                al_sym("ko"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{24}),
                al_sym("ke"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{32})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("!="), al_sym("ko"), int64_t{0}),
                sexp(al_sym("u>"), al_sym("ke"), al_sym("ko"))
              ),
              sexp(
                al_sym("sys-void"),
                al_sym("munmap"),
                al_sym("ko"),
                sexp(al_sym("-"), al_sym("ke"), al_sym("ko"))
              )
            ),
            sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("kn"), al_sym("kw")),
            sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("kb"), int64_t{2228224})
          ),
          sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
        ),
        sexp(al_sym("call-void"), "rt_w2p_pool_init_abort", int64_t{0}, al_sym("plk"))
      )
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("<"),
        sexp(al_sym("sys"), al_sym("mprotect"), al_sym("blk"), int64_t{4096}, int64_t{0}),
        int64_t{0}
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("k"), al_sym("i64"), int64_t{0})),
        sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("blk"), int64_t{2228224}),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("k"), al_sym("i")),
          sexp(
            al_sym("let*"),
            sexp(
              sexp(
                al_sym("dp"),
                al_sym("ptr"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("+"), al_sym("descs"), sexp(al_sym("*"), al_sym("k"), int64_t{40}))
                )
              ),
              sexp(
                al_sym("$x2"),
                al_sym("kb"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{0}),
                al_sym("kn"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{8}),
                al_sym("kw"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{16}),
                al_sym("ko"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{24}),
                al_sym("ke"),
                sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{32})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("and"),
                sexp(al_sym("!="), al_sym("ko"), int64_t{0}),
                sexp(al_sym("u>"), al_sym("ke"), al_sym("ko"))
              ),
              sexp(
                al_sym("sys-void"),
                al_sym("munmap"),
                al_sym("ko"),
                sexp(al_sym("-"), al_sym("ke"), al_sym("ko"))
              )
            ),
            sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("kn"), al_sym("kw")),
            sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("kb"), int64_t{2228224})
          ),
          sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
        ),
        sexp(al_sym("call-void"), "rt_w2p_pool_init_abort", int64_t{0}, al_sym("plk"))
      )
    ),
    sexp(
      al_sym("$x8"),
      sexp(
        al_sym("wsz"),
        al_sym("wsz0"),
        al_sym("mfl"),
        al_sym("mfl0"),
        al_sym("ns"),
        sexp(
          al_sym("sys"),
          al_sym("mmap"),
          int64_t{0},
          al_sym("wsz"),
          int64_t{3},
          al_sym("mfl"),
          int64_t{-1},
          int64_t{0}
        )
      ),
      sexp(
        al_sym("$x11"),
        sexp(
          al_sym("and"),
          sexp(
            al_sym("or"),
            sexp(al_sym("<="), al_sym("ns"), int64_t{0}),
            sexp(al_sym("u>"), al_sym("ns"), int64_t{-4096})
          ),
          sexp(al_sym("!="), al_sym("mfl"), int64_t{34})
        ),
        sexp(
          al_sym("$x10"),
          al_sym("wsz"),
          int64_t{16777216},
          al_sym("mfl"),
          int64_t{34},
          al_sym("ns"),
          sexp(
            al_sym("sys"),
            al_sym("mmap"),
            int64_t{0},
            al_sym("wsz"),
            int64_t{3},
            int64_t{34},
            int64_t{-1},
            int64_t{0}
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("<="), al_sym("ns"), int64_t{0}),
          sexp(al_sym("u>"), al_sym("ns"), int64_t{-4096})
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("k"), al_sym("i64"), int64_t{0})),
          sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("blk"), int64_t{2228224}),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("k"), al_sym("i")),
            sexp(
              al_sym("let*"),
              sexp(
                sexp(
                  al_sym("dp"),
                  al_sym("ptr"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("+"), al_sym("descs"), sexp(al_sym("*"), al_sym("k"), int64_t{40}))
                  )
                ),
                sexp(
                  al_sym("$x2"),
                  al_sym("kb"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{0}),
                  al_sym("kn"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{8}),
                  al_sym("kw"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{16}),
                  al_sym("ko"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{24}),
                  al_sym("ke"),
                  sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{32})
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("!="), al_sym("ko"), int64_t{0}),
                  sexp(al_sym("u>"), al_sym("ke"), al_sym("ko"))
                ),
                sexp(
                  al_sym("sys-void"),
                  al_sym("munmap"),
                  al_sym("ko"),
                  sexp(al_sym("-"), al_sym("ke"), al_sym("ko"))
                )
              ),
              sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("kn"), al_sym("kw")),
              sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("kb"), int64_t{2228224})
            ),
            sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
          ),
          sexp(al_sym("call-void"), "rt_w2p_pool_init_abort", int64_t{0}, al_sym("plk"))
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("mfl"), int64_t{16418}),
        sexp(al_sym("call-void"), "rt_w1s_thp_hint", al_sym("ns"), al_sym("wsz"), int64_t{0})
      ),
      sexp(
        al_sym("$x9"),
        sexp(al_sym("os"), int64_t{0}, al_sym("oe"), int64_t{0}),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("mfl"), int64_t{16418}),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("osz"),
              sexp(al_sym("shl"), al_sym("wsz"), int64_t{1}),
              al_sym("om"),
              sexp(
                al_sym("sys"),
                al_sym("mmap"),
                int64_t{0},
                al_sym("osz"),
                int64_t{3},
                int64_t{16418},
                int64_t{-1},
                int64_t{0}
              )
            ),
            sexp(
              al_sym("$x11"),
              sexp(
                al_sym("and"),
                sexp(al_sym(">"), al_sym("om"), int64_t{0}),
                sexp(al_sym("u<="), al_sym("om"), int64_t{-4096})
              ),
              sexp(
                al_sym("$x10"),
                al_sym("os"),
                al_sym("om"),
                al_sym("oe"),
                sexp(al_sym("+"), al_sym("om"), al_sym("osz"))
              )
            )
          )
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("$x2"),
              al_sym("lid"),
              sexp(al_sym("call"), "rt_w2p_alloc_local_id"),
              al_sym("tc"),
              sexp(al_sym("+"), al_sym("blk"), int64_t{2097152})
            ),
            sexp(al_sym("tp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("tc"))),
            sexp(
              al_sym("dp"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), al_sym("descs"), sexp(al_sym("*"), al_sym("i"), int64_t{40}))
              )
            )
          ),
          sexp(
            al_sym("$x3"),
            al_sym("tp"),
            int64_t{0},
            al_sym("tc"),
            int64_t{8},
            sexp(
              al_sym("or"),
              sexp(al_sym("shl"), al_sym("nid"), int64_t{32}),
              sexp(al_sym("and"), al_sym("lid"), int64_t{4294967295LL})
            ),
            int64_t{16},
            al_sym("ns"),
            int64_t{24},
            sexp(al_sym("+"), al_sym("ns"), al_sym("wsz")),
            int64_t{32},
            al_sym("wsz"),
            int64_t{40},
            al_sym("os"),
            int64_t{48},
            al_sym("oe"),
            int64_t{56},
            al_sym("os"),
            int64_t{64},
            int64_t{0},
            int64_t{72},
            int64_t{0},
            int64_t{80},
            al_sym("wsz"),
            int64_t{120},
            int64_t{0},
            int64_t{136},
            int64_t{0}
          ),
          sexp(al_sym("store"), al_sym("val"), al_sym("tp"), int64_t{232}, sexp(nullptr)),
          sexp(al_sym("store"), al_sym("val"), al_sym("tp"), int64_t{240}, sexp(nullptr)),
          sexp(al_sym("store"), al_sym("val"), al_sym("tp"), int64_t{248}, sexp(nullptr)),
          sexp(al_sym("store"), al_sym("val"), al_sym("tp"), int64_t{256}, sexp(nullptr)),
          sexp(
            al_sym("$x3"),
            al_sym("tp"),
            int64_t{272},
            int64_t{2},
            int64_t{504},
            sexp(al_sym("+"), al_sym("blk"), int64_t{131072})
          ),
          sexp(al_sym("store"), al_sym("val"), al_sym("tp"), int64_t{65480}, sexp(nullptr)),
          sexp(al_sym("store"), al_sym("i64"), al_sym("tp"), int64_t{69648}, int64_t{0}),
          sexp(
            al_sym("$x3"),
            al_sym("dp"),
            int64_t{0},
            al_sym("blk"),
            int64_t{8},
            al_sym("ns"),
            int64_t{16},
            al_sym("wsz"),
            int64_t{24},
            al_sym("os"),
            int64_t{32},
            al_sym("oe")
          )
        )
      )
    )
  ), sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))), sexp(al_sym("set!"), al_sym("i"), int64_t{0}), sexp(al_sym("while"), sexp(al_sym("<"), al_sym("i"), al_sym("nw")), sexp(
    al_sym("impl"),
    sexp(
      al_sym("apple"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("dp"),
            al_sym("ptr"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("+"), al_sym("descs"), sexp(al_sym("*"), al_sym("i"), int64_t{40}))
            )
          ),
          sexp(
            al_sym("$x2"),
            al_sym("blk"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{0}),
            al_sym("tc"),
            sexp(al_sym("+"), al_sym("blk"), int64_t{2097152}),
            al_sym("hout"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8})),
            al_sym("tid"),
            sexp(
              al_sym("call"),
              "rt_pal_thread_spawn_tc_lib",
              sexp(al_sym("sym-addr"), "rt_pool_worker_entry"),
              int64_t{0},
              al_sym("tc"),
              al_sym("hout"),
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym(">="), al_sym("tid"), int64_t{0}),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("load-acq"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_lib_init_state")),
                int64_t{0}
              ),
              int64_t{0}
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("ep"),
                al_sym("ptr"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("sym-addr"), "rt_lib_pool_thr"),
                    sexp(al_sym("shl"), al_sym("i"), int64_t{4})
                  )
                )
              )
            ),
            sexp(
              al_sym("$x3"),
              al_sym("ep"),
              int64_t{0},
              sexp(
                al_sym("$x20"),
                sexp(al_sym("$x6"), al_sym("hout"), int64_t{0}),
                int64_t{1},
                int64_t{63}
              ),
              int64_t{8},
              al_sym("tc")
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("tid"), int64_t{0}),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("k"), al_sym("i")),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("k"), al_sym("nw")),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(
                    al_sym("dp2"),
                    al_sym("ptr"),
                    sexp(
                      al_sym("i64->ptr"),
                      sexp(al_sym("+"), al_sym("descs"), sexp(al_sym("*"), al_sym("k"), int64_t{40}))
                    )
                  ),
                  sexp(
                    al_sym("$x2"),
                    al_sym("kb"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("dp2"), int64_t{0}),
                    al_sym("kn"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("dp2"), int64_t{8}),
                    al_sym("kw"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("dp2"), int64_t{16}),
                    al_sym("ko"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("dp2"), int64_t{24}),
                    al_sym("ke"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("dp2"), int64_t{32})
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("!="), al_sym("ko"), int64_t{0}),
                    sexp(al_sym("u>"), al_sym("ke"), al_sym("ko"))
                  ),
                  sexp(
                    al_sym("sys-void"),
                    al_sym("munmap"),
                    al_sym("ko"),
                    sexp(al_sym("-"), al_sym("ke"), al_sym("ko"))
                  )
                ),
                sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("kn"), al_sym("kw")),
                sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("kb"), int64_t{2228224})
              ),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
            ),
            sexp(al_sym("call-void"), "rt_w2p_pool_init_abort", al_sym("i"), al_sym("plk"))
          )
        )
      )
    ),
    sexp(
      al_sym("android"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("dp"),
            al_sym("ptr"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("+"), al_sym("descs"), sexp(al_sym("*"), al_sym("i"), int64_t{40}))
            )
          ),
          sexp(
            al_sym("$x2"),
            al_sym("blk"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{0}),
            al_sym("tc"),
            sexp(al_sym("+"), al_sym("blk"), int64_t{2097152}),
            al_sym("hout"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{8})),
            al_sym("tid"),
            sexp(
              al_sym("call"),
              "rt_pal_thread_spawn_tc",
              sexp(al_sym("sym-addr"), "rt_pool_worker_entry"),
              int64_t{0},
              al_sym("tc"),
              al_sym("hout")
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym(">="), al_sym("tid"), int64_t{0}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("ep"),
                al_sym("ptr"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("sym-addr"), "rt_lib_pool_thr"),
                    sexp(al_sym("shl"), al_sym("i"), int64_t{4})
                  )
                )
              )
            ),
            sexp(
              al_sym("$x3"),
              al_sym("ep"),
              int64_t{0},
              sexp(al_sym("$x6"), al_sym("hout"), int64_t{0}),
              int64_t{8},
              al_sym("tc")
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("<"), al_sym("tid"), int64_t{0}),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("k"), al_sym("i")),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("k"), al_sym("nw")),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(
                    al_sym("dp2"),
                    al_sym("ptr"),
                    sexp(
                      al_sym("i64->ptr"),
                      sexp(al_sym("+"), al_sym("descs"), sexp(al_sym("*"), al_sym("k"), int64_t{40}))
                    )
                  ),
                  sexp(
                    al_sym("$x2"),
                    al_sym("kb"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("dp2"), int64_t{0}),
                    al_sym("kn"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("dp2"), int64_t{8}),
                    al_sym("kw"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("dp2"), int64_t{16}),
                    al_sym("ko"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("dp2"), int64_t{24}),
                    al_sym("ke"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("dp2"), int64_t{32})
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("!="), al_sym("ko"), int64_t{0}),
                    sexp(al_sym("u>"), al_sym("ke"), al_sym("ko"))
                  ),
                  sexp(
                    al_sym("sys-void"),
                    al_sym("munmap"),
                    al_sym("ko"),
                    sexp(al_sym("-"), al_sym("ke"), al_sym("ko"))
                  )
                ),
                sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("kn"), al_sym("kw")),
                sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("kb"), int64_t{2228224})
              ),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
            ),
            sexp(
              al_sym("$x48"),
              sexp(al_sym("sym-addr"), "rt_pool_nworkers"),
              int64_t{0},
              al_sym("i")
            ),
            sexp(
              al_sym("$x48"),
              sexp(al_sym("sym-addr"), "rt_pool_inited"),
              int64_t{0},
              sexp(al_sym("$x20"), int64_t{1}, al_sym("i"), int64_t{8})
            ),
            sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("plk")),
            sexp(al_sym("ret"))
          )
        )
      )
    ),
    sexp(
      al_sym("portable"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("dp"),
            al_sym("ptr"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("+"), al_sym("descs"), sexp(al_sym("*"), al_sym("i"), int64_t{40}))
            )
          ),
          sexp(
            al_sym("$x2"),
            al_sym("blk"),
            sexp(al_sym("load"), al_sym("i64"), al_sym("dp"), int64_t{0}),
            al_sym("tc"),
            sexp(al_sym("+"), al_sym("blk"), int64_t{2097152}),
            al_sym("tid"),
            sexp(
              al_sym("call"),
              "rt_pal_spawn_thread",
              sexp(al_sym("sym-addr"), "rt_pool_worker_entry"),
              int64_t{0},
              al_sym("blk"),
              int64_t{2097152},
              al_sym("tc"),
              int64_t{0}
            )
          )
        ),
        sexp(
          al_sym("impl"),
          sexp(al_sym("static"), sexp(al_sym("progn"))),
          sexp(
            al_sym("linux"),
            sexp(
              al_sym("if"),
              sexp(al_sym("u<="), al_sym("tid"), int64_t{-4096}),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("ep"),
                    al_sym("ptr"),
                    sexp(
                      al_sym("i64->ptr"),
                      sexp(al_sym("+"), sexp(al_sym("sym-addr"), "rt_lib_pool_thr"), sexp(al_sym("shl"), al_sym("i"), int64_t{4}))
                    )
                  )
                ),
                sexp(al_sym("$x3"), al_sym("ep"), int64_t{0}, al_sym("tid"), int64_t{8}, al_sym("tc"))
              )
            )
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("u>"), al_sym("tid"), int64_t{-4096}),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("k"), al_sym("i")),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("k"), al_sym("nw")),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(
                    al_sym("dp2"),
                    al_sym("ptr"),
                    sexp(
                      al_sym("i64->ptr"),
                      sexp(al_sym("+"), al_sym("descs"), sexp(al_sym("*"), al_sym("k"), int64_t{40}))
                    )
                  ),
                  sexp(
                    al_sym("$x2"),
                    al_sym("kb"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("dp2"), int64_t{0}),
                    al_sym("kn"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("dp2"), int64_t{8}),
                    al_sym("kw"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("dp2"), int64_t{16}),
                    al_sym("ko"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("dp2"), int64_t{24}),
                    al_sym("ke"),
                    sexp(al_sym("load"), al_sym("i64"), al_sym("dp2"), int64_t{32})
                  )
                ),
                sexp(
                  al_sym("if"),
                  sexp(
                    al_sym("and"),
                    sexp(al_sym("!="), al_sym("ko"), int64_t{0}),
                    sexp(al_sym("u>"), al_sym("ke"), al_sym("ko"))
                  ),
                  sexp(
                    al_sym("sys-void"),
                    al_sym("munmap"),
                    al_sym("ko"),
                    sexp(al_sym("-"), al_sym("ke"), al_sym("ko"))
                  )
                ),
                sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("kn"), al_sym("kw")),
                sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("kb"), int64_t{2228224})
              ),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
            ),
            sexp(al_sym("call-void"), "rt_w2p_pool_init_abort", al_sym("i"), al_sym("plk"))
          )
        )
      )
    )
  ), sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))), sexp(
    al_sym("$x48"),
    sexp(al_sym("sym-addr"), "rt_pool_inited"),
    int64_t{0},
    sexp(
      al_sym("$x20"),
      int64_t{1},
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("mfl0"), int64_t{16418}),
        al_sym("cap"),
        al_sym("nw")
      ),
      int64_t{8}
    )
  ), sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("plk")))))));
}

/// Compact Wave 2 parallel work-stealing pool routines (part 14).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_14() {
  return sexp(sexp(
    al_sym("routine"),
    "rt_w2p_pool_run_l0",
    sexp(sexp(al_sym("job"), al_sym("i64"))),
    al_sym("->"),
    nullptr,
    sexp(
      al_sym("$x8"),
      sexp(
        al_sym("save_buf"),
        sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{3088})),
        al_sym("jn"),
        sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("job")), int64_t{8}),
        al_sym("slim"),
        sexp(al_sym("tc-load"), al_sym("stack-limit")),
        al_sym("can_steal"),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("=="), al_sym("slim"), int64_t{0}),
            sexp(
              al_sym("and"),
              sexp(al_sym("u<="), al_sym("slim"), int64_t{-8193}),
              sexp(
                al_sym("u>"),
                sexp(al_sym("fp-get")),
                sexp(al_sym("+"), al_sym("slim"), int64_t{8192})
              )
            )
          ),
          int64_t{1},
          int64_t{0}
        )
      ),
      sexp(
        al_sym("$x12"),
        al_sym("can_steal"),
        sexp(al_sym("call-void"), "rt_w2p_pool_enter_steal", al_sym("save_buf"), int64_t{0})
      ),
      sexp(
        al_sym("$x48"),
        sexp(al_sym("sym-addr"), "rt_pool_l0_done"),
        int64_t{0},
        int64_t{0}
      ),
      sexp(
        al_sym("$x48"),
        sexp(al_sym("sym-addr"), "rt_pool_l0_job"),
        int64_t{0},
        al_sym("job")
      ),
      sexp(
        al_sym("xadd"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_l0_gen")),
        int64_t{0},
        int64_t{1}
      ),
      sexp(
        al_sym("xadd"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_wake_seq")),
        int64_t{0},
        int64_t{1}
      ),
      sexp(
        al_sym("sys-void"),
        al_sym("futex"),
        sexp(al_sym("sym-addr"), "rt_pool_wake_seq"),
        int64_t{129},
        sexp(
          al_sym("load-acq"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_nworkers")),
          int64_t{0}
        ),
        int64_t{0},
        int64_t{0},
        int64_t{0}
      ),
      sexp(
        al_sym("$x12"),
        al_sym("can_steal"),
        sexp(
          al_sym("progn"),
          sexp(
            al_sym("call-void"),
            "rt_w2p_pool_grow",
            sexp(al_sym("-"), al_sym("jn"), int64_t{1})
          ),
          sexp(
            al_sym("while"),
            sexp(al_sym("=="), int64_t{1}, int64_t{1}),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("idx"),
                sexp(
                  al_sym("xadd"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{16},
                  int64_t{1}
                )
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("u>="), al_sym("idx"), al_sym("jn")),
                sexp(al_sym("break"))
              ),
              sexp(al_sym("call-void"), "rt_pool_exec_task", al_sym("job"), al_sym("idx"))
            )
          )
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("nw"),
            al_sym("i64"),
            sexp(
              al_sym("load-acq"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_nworkers")),
              int64_t{0}
            )
          ),
          sexp(
            al_sym("done_p"),
            al_sym("ptr"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_l0_done"))
          ),
          sexp(al_sym("sp"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("sp"), int64_t{1024}),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("u>="),
              sexp(al_sym("load-acq"), al_sym("i64"), al_sym("done_p"), int64_t{0}),
              al_sym("nw")
            ),
            sexp(al_sym("break"))
          ),
          sexp(al_sym("spin-hint")),
          sexp(al_sym("set!"), al_sym("sp"), sexp(al_sym("+"), al_sym("sp"), int64_t{1}))
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("=="), int64_t{1}, int64_t{1}),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("d"), sexp(al_sym("load-acq"), al_sym("i64"), al_sym("done_p"), int64_t{0})),
            sexp(
              al_sym("if"),
              sexp(al_sym("u>="), al_sym("d"), al_sym("nw")),
              sexp(al_sym("break"))
            ),
            sexp(
              al_sym("sys-void"),
              al_sym("futex"),
              sexp(al_sym("sym-addr"), "rt_pool_l0_done"),
              int64_t{128},
              al_sym("d"),
              int64_t{0},
              int64_t{0},
              int64_t{0}
            )
          )
        )
      ),
      sexp(al_sym("$x48"), sexp(al_sym("sym-addr"), "rt_pool_l0_job"), int64_t{0}, int64_t{0}),
      sexp(
        al_sym("$x12"),
        al_sym("can_steal"),
        sexp(al_sym("call-void"), "rt_w2p_pool_exit_steal", al_sym("save_buf"))
      )
    )
  ), sexp(al_sym("routine"), "rt_b_pmap", sexp(sexp(al_sym("fn"), al_sym("val")), sexp(al_sym("xs"), al_sym("val"))), al_sym("->"), sexp(al_sym("val")), sexp(
    al_sym("if"),
    sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_sb_cap_err"),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("!="),
      sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("fn")), int64_t{7}),
      int64_t{4}
    ),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_err_notfn"),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(
    al_sym("impl"),
    sexp(al_sym("wasm32"), sexp(al_sym("progn"))),
    sexp(
      al_sym("portable"),
      sexp(
        al_sym("call-void"),
        "rt_ext_bytes_prescan_no_host",
        sexp(al_sym("val->i64"), al_sym("fn"))
      ),
      sexp(
        al_sym("call-void"),
        "rt_ext_bytes_prescan_no_host",
        sexp(al_sym("val->i64"), al_sym("xs"))
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), sexp(al_sym("val->i64"), al_sym("xs")), int64_t{7}),
    sexp(al_sym("ret"), sexp(nullptr))
  ), sexp(al_sym("let"), sexp(
    sexp(al_sym("cur"), al_sym("val"), al_sym("xs")),
    sexp(al_sym("cnt"), al_sym("i64"), int64_t{0})
  ), sexp(
    al_sym("while"),
    sexp(al_sym("!="), sexp(al_sym("val->i64"), al_sym("cur")), int64_t{7}),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("!="),
        sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("cur")), int64_t{7}),
        int64_t{1}
      ),
      sexp(
        al_sym("progn"),
        sexp(al_sym("call-void"), "rt_err_pair"),
        sexp(al_sym("ret"), sexp(nullptr))
      )
    ),
    sexp(al_sym("set!"), al_sym("cnt"), sexp(al_sym("+"), al_sym("cnt"), int64_t{1})),
    sexp(
      al_sym("set!"),
      al_sym("cur"),
      sexp(
        al_sym("load"),
        al_sym("val"),
        sexp(
          al_sym("i64->ptr"),
          sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("cur")), int64_t{1})
        ),
        int64_t{16}
      )
    )
  ), sexp(al_sym("impl"), sexp(
    al_sym("wasm32"),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("racc"), al_sym("val"), sexp(nullptr)),
        sexp(al_sym("c3"), al_sym("val"), al_sym("xs"))
      ),
      sexp(
        al_sym("while"),
        sexp(
          al_sym("=="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("c3")), int64_t{7}),
          int64_t{1}
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("hd"),
              al_sym("val"),
              sexp(
                al_sym("load"),
                al_sym("val"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("c3")), int64_t{1})
                ),
                int64_t{8}
              )
            ),
            sexp(
              al_sym("tl"),
              al_sym("val"),
              sexp(
                al_sym("load"),
                al_sym("val"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("c3")), int64_t{1})
                ),
                int64_t{16}
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("c3"), al_sym("tl")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("rv"),
                al_sym("val"),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("arena-depth")), int64_t{0}),
                  sexp(al_sym("call-clo"), al_sym("fn"), al_sym("hd")),
                  sexp(al_sym("call"), "rt_w2p_wasm_call1", al_sym("fn"), al_sym("hd"))
                )
              )
            ),
            sexp(
              al_sym("set!"),
              al_sym("racc"),
              sexp(al_sym("call"), "rt_b_cons", al_sym("rv"), al_sym("racc"))
            )
          )
        )
      ),
      sexp(al_sym("ret"), sexp(al_sym("call"), "rt_b_reverse", al_sym("racc")))
    )
  ), sexp(al_sym("portable"), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("cnt"), int64_t{1}),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("el"),
          al_sym("val"),
          sexp(
            al_sym("load"),
            al_sym("val"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("xs")), int64_t{1})
            ),
            int64_t{8}
          )
        ),
        sexp(
          al_sym("av"),
          al_sym("val"),
          sexp(al_sym("call"), "rt_w2p_alloc_vec_nil", int64_t{1})
        )
      ),
      sexp(
        al_sym("call-void"),
        "rt_rem_slot",
        sexp(
          al_sym("+"),
          sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("av")), int64_t{5}),
          int64_t{16}
        ),
        sexp(al_sym("val->i64"), al_sym("el"))
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("r"),
            al_sym("val"),
            sexp(al_sym("call"), "rt_call_clo_task_vec", al_sym("fn"), al_sym("av"))
          )
        ),
        sexp(al_sym("ret"), sexp(al_sym("call"), "rt_b_cons", al_sym("r"), sexp(nullptr)))
      )
    )
  ), sexp(
    al_sym("$x9"),
    sexp(
      al_sym("use_pool"),
      int64_t{0},
      al_sym("l0lk"),
      sexp(al_sym("sym-addr"), "rt_pool_l0_lock")
    ),
    sexp(
      al_sym("$x11"),
      sexp(
        al_sym("and"),
        sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("non-main")), int64_t{2}),
        sexp(al_sym("=="), sexp(al_sym("call"), "rt_w2p_in_jit_call_p"), int64_t{0})
      ),
      sexp(al_sym("call-void"), "rt_w2p_enter_multicore"),
      sexp(al_sym("call-void"), "rt_pool_ensure_init"),
      sexp(
        al_sym("if"),
        sexp(
          al_sym(">"),
          sexp(
            al_sym("load-acq"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_nworkers")),
            int64_t{0}
          ),
          int64_t{0}
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
          sexp(
            al_sym("cas"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("l0lk")),
            int64_t{0},
            int64_t{0},
            int64_t{1}
          ),
          sexp(
            al_sym("$x11"),
            al_sym("ok"),
            sexp(al_sym("call-void"), "rt_w2p_tc_lock_set", int64_t{4}),
            sexp(al_sym("set!"), al_sym("use_pool"), int64_t{1})
          )
        )
      )
    ),
    sexp(
      al_sym("$x12"),
      al_sym("use_pool"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("$x2"),
            al_sym("job"),
            sexp(al_sym("call"), "rt_w2p_pool_prep_job", int64_t{0}, al_sym("cnt"), al_sym("l0lk")),
            al_sym("in_a"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{32}
            )
          ),
          sexp(al_sym("c2"), al_sym("val"), al_sym("xs")),
          sexp(al_sym("i"), al_sym("i64"), int64_t{0})
        ),
        sexp(al_sym("$x50"), al_sym("job"), int64_t{56}, al_sym("fn")),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("i"), al_sym("cnt")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("hd"),
                al_sym("val"),
                sexp(
                  al_sym("load"),
                  al_sym("val"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("c2")), int64_t{1})
                  ),
                  int64_t{8}
                )
              ),
              sexp(
                al_sym("tl"),
                al_sym("val"),
                sexp(
                  al_sym("load"),
                  al_sym("val"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("c2")), int64_t{1})
                  ),
                  int64_t{16}
                )
              )
            ),
            sexp(
              al_sym("storex"),
              al_sym("val"),
              sexp(al_sym("i64->ptr"), al_sym("in_a")),
              al_sym("i"),
              int64_t{8},
              int64_t{0},
              al_sym("hd")
            ),
            sexp(al_sym("set!"), al_sym("c2"), al_sym("tl")),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          )
        ),
        sexp(al_sym("call-void"), "rt_w2p_pool_run_l0", al_sym("job")),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("out_a"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{40}
            ),
            al_sym("mbytes"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{48}
            ),
            al_sym("local_out"),
            sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{1008})),
            al_sym("res_arr"),
            al_sym("out_a")
          ),
          sexp(
            al_sym("$x13"),
            al_sym("mbytes"),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("memcpy"),
                sexp(al_sym("i64->ptr"), al_sym("local_out")),
                sexp(al_sym("i64->ptr"), al_sym("out_a")),
                sexp(al_sym("shl"), al_sym("cnt"), int64_t{3})
              ),
              sexp(al_sym("set!"), al_sym("res_arr"), al_sym("local_out"))
            )
          ),
          sexp(al_sym("call-void"), "rt_w2p_tc_lock_clr", int64_t{4}),
          sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("l0lk")),
          sexp(
            al_sym("call-void"),
            "rt_w2p_pool_check_traps",
            al_sym("res_arr"),
            al_sym("cnt"),
            sexp(al_sym("$x12"), al_sym("mbytes"), int64_t{1}, int64_t{0}),
            al_sym("job"),
            int64_t{0}
          ),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("tc0"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("base")))),
            sexp(
              al_sym("$x45"),
              sexp(al_sym("+"), al_sym("tc0"), int64_t{69656}),
              int64_t{0},
              sexp(al_sym("$x12"), al_sym("mbytes"), al_sym("job"), int64_t{0})
            ),
            sexp(
              al_sym("$x45"),
              sexp(al_sym("+"), al_sym("tc0"), int64_t{69664}),
              int64_t{0},
              al_sym("mbytes")
            ),
            sexp(
              al_sym("$x45"),
              sexp(al_sym("+"), al_sym("tc0"), int64_t{69672}),
              int64_t{0},
              al_sym("res_arr")
            ),
            sexp(
              al_sym("$x45"),
              sexp(al_sym("+"), al_sym("tc0"), int64_t{69680}),
              int64_t{0},
              al_sym("cnt")
            ),
            sexp(
              al_sym("$x45"),
              sexp(al_sym("+"), al_sym("tc0"), int64_t{69688}),
              int64_t{0},
              int64_t{0}
            )
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(al_sym("acc"), al_sym("val"), sexp(nullptr)),
              sexp(al_sym("k"), al_sym("i64"), sexp(al_sym("-"), al_sym("cnt"), int64_t{1}))
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym(">="), al_sym("k"), int64_t{0}),
              sexp(
                al_sym("let*"),
                sexp(
                  sexp(
                    al_sym("enc"),
                    al_sym("i64"),
                    sexp(
                      al_sym("loadx"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("res_arr")),
                      al_sym("k"),
                      int64_t{8},
                      int64_t{0}
                    )
                  ),
                  sexp(
                    al_sym("dv"),
                    al_sym("val"),
                    sexp(al_sym("call"), "rt_w2p_pool_dec_out", al_sym("enc"), int64_t{0})
                  )
                ),
                sexp(
                  al_sym("storex"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("res_arr")),
                  al_sym("k"),
                  int64_t{8},
                  int64_t{0},
                  int64_t{0}
                ),
                sexp(
                  al_sym("set!"),
                  al_sym("acc"),
                  sexp(al_sym("call"), "rt_b_cons", al_sym("dv"), al_sym("acc"))
                )
              ),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("-"), al_sym("k"), int64_t{1}))
            ),
            sexp(
              al_sym("$x12"),
              al_sym("mbytes"),
              sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("job"), al_sym("mbytes"))
            ),
            sexp(
              al_sym("let"),
              sexp(sexp(al_sym("tc1"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("base")))),
              sexp(
                al_sym("$x45"),
                sexp(al_sym("+"), al_sym("tc1"), int64_t{69656}),
                int64_t{0},
                int64_t{0}
              ),
              sexp(
                al_sym("$x45"),
                sexp(al_sym("+"), al_sym("tc1"), int64_t{69664}),
                int64_t{0},
                int64_t{0}
              ),
              sexp(
                al_sym("$x45"),
                sexp(al_sym("+"), al_sym("tc1"), int64_t{69672}),
                int64_t{0},
                int64_t{0}
              ),
              sexp(
                al_sym("$x45"),
                sexp(al_sym("+"), al_sym("tc1"), int64_t{69680}),
                int64_t{0},
                int64_t{0}
              ),
              sexp(
                al_sym("$x45"),
                sexp(al_sym("+"), al_sym("tc1"), int64_t{69688}),
                int64_t{0},
                int64_t{0}
              )
            ),
            sexp(al_sym("ret"), al_sym("acc"))
          )
        )
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(al_sym("racc"), al_sym("val"), sexp(nullptr)),
        sexp(al_sym("c3"), al_sym("val"), al_sym("xs")),
        sexp(
          al_sym("av"),
          al_sym("val"),
          sexp(al_sym("call"), "rt_w2p_alloc_vec_nil", int64_t{1})
        )
      ),
      sexp(
        al_sym("while"),
        sexp(
          al_sym("=="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("c3")), int64_t{7}),
          int64_t{1}
        ),
        sexp(al_sym("call-void"), "rt_w1s_sb_tick"),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("hd"),
              al_sym("val"),
              sexp(
                al_sym("load"),
                al_sym("val"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("c3")), int64_t{1})
                ),
                int64_t{8}
              )
            ),
            sexp(
              al_sym("tl"),
              al_sym("val"),
              sexp(
                al_sym("load"),
                al_sym("val"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("c3")), int64_t{1})
                ),
                int64_t{16}
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("c3"), al_sym("tl")),
          sexp(
            al_sym("call-void"),
            "rt_rem_slot",
            sexp(
              al_sym("+"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("av")), int64_t{5}),
              int64_t{16}
            ),
            sexp(al_sym("val->i64"), al_sym("hd"))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("rv"),
                al_sym("val"),
                sexp(al_sym("call"), "rt_call_clo_task_vec", al_sym("fn"), al_sym("av"))
              )
            ),
            sexp(
              al_sym("set!"),
              al_sym("racc"),
              sexp(al_sym("call"), "rt_b_cons", al_sym("rv"), al_sym("racc"))
            )
          )
        )
      ),
      sexp(al_sym("ret"), sexp(al_sym("call"), "rt_b_reverse", al_sym("racc")))
    )
  ))))));
}

/// Compact Wave 2 parallel work-stealing pool routines (part 15).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_15() {
  return sexp(sexp(al_sym("routine"), "rt_b_pmap_vec", sexp(sexp(al_sym("fn"), al_sym("val")), sexp(al_sym("v"), al_sym("val"))), al_sym("->"), sexp(al_sym("val")), sexp(
    al_sym("if"),
    sexp(
      al_sym("!="),
      sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("fn")), int64_t{7}),
      int64_t{4}
    ),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_err_notfn"),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(al_sym("let"), sexp(sexp(al_sym("wv"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("v")))), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wv"), int64_t{7}), int64_t{5}),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("and"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wv"), int64_t{5})),
            int64_t{0}
          ),
          int64_t{248}
        ),
        int64_t{104}
      )
    ),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_err_type"),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(
    al_sym("impl"),
    sexp(al_sym("wasm32"), sexp(al_sym("progn"))),
    sexp(
      al_sym("portable"),
      sexp(
        al_sym("call-void"),
        "rt_ext_bytes_prescan_no_host",
        sexp(al_sym("val->i64"), al_sym("fn"))
      ),
      sexp(al_sym("call-void"), "rt_ext_bytes_prescan_no_host", al_sym("wv"))
    )
  ), sexp(al_sym("let"), sexp(
    sexp(
      al_sym("n"),
      al_sym("i64"),
      sexp(
        al_sym("load"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wv"), int64_t{5})),
        int64_t{8}
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("n"), int64_t{0}),
    sexp(al_sym("ret"), sexp(al_sym("call"), "rt_w2p_alloc_vec_nil", int64_t{0}))
  ), sexp(al_sym("impl"), sexp(
    al_sym("wasm32"),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("out"),
          al_sym("val"),
          sexp(al_sym("call"), "rt_w2p_alloc_vec_nil", al_sym("n"))
        ),
        sexp(al_sym("i"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("i"), al_sym("n")),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("el"),
              al_sym("val"),
              sexp(
                al_sym("loadx"),
                al_sym("val"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5})
                ),
                al_sym("i"),
                int64_t{8},
                int64_t{16}
              )
            ),
            sexp(
              al_sym("rv"),
              al_sym("val"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("arena-depth")), int64_t{0}),
                sexp(al_sym("call-clo"), al_sym("fn"), al_sym("el")),
                sexp(al_sym("call"), "rt_w2p_wasm_call1", al_sym("fn"), al_sym("el"))
              )
            )
          ),
          sexp(
            al_sym("call-void"),
            "rt_rem_slot",
            sexp(
              al_sym("+"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{5}),
              sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("i"), int64_t{3}))
            ),
            sexp(al_sym("val->i64"), al_sym("rv"))
          )
        ),
        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
      ),
      sexp(al_sym("ret"), al_sym("out"))
    )
  ), sexp(al_sym("portable"), sexp(
    al_sym("$x9"),
    sexp(
      al_sym("use_pool"),
      int64_t{0},
      al_sym("l0lk"),
      sexp(al_sym("sym-addr"), "rt_pool_l0_lock")
    ),
    sexp(
      al_sym("$x11"),
      sexp(
        al_sym("and"),
        sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("non-main")), int64_t{2}),
        sexp(al_sym(">="), al_sym("n"), int64_t{4}),
        sexp(al_sym("=="), sexp(al_sym("call"), "rt_w2p_in_jit_call_p"), int64_t{0})
      ),
      sexp(al_sym("call-void"), "rt_w2p_enter_multicore"),
      sexp(al_sym("call-void"), "rt_pool_ensure_init"),
      sexp(
        al_sym("if"),
        sexp(
          al_sym(">"),
          sexp(
            al_sym("load-acq"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_nworkers")),
            int64_t{0}
          ),
          int64_t{0}
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
          sexp(
            al_sym("cas"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("l0lk")),
            int64_t{0},
            int64_t{0},
            int64_t{1}
          ),
          sexp(
            al_sym("$x11"),
            al_sym("ok"),
            sexp(al_sym("call-void"), "rt_w2p_tc_lock_set", int64_t{4}),
            sexp(al_sym("set!"), al_sym("use_pool"), int64_t{1})
          )
        )
      )
    ),
    sexp(
      al_sym("$x12"),
      al_sym("use_pool"),
      sexp(
        al_sym("if"),
        sexp(al_sym("<="), al_sym("n"), int64_t{126}),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("job"),
            sexp(al_sym("call"), "rt_w2p_pool_prep_job", int64_t{0}, al_sym("n"), al_sym("l0lk")),
            al_sym("in_a"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{32}
            ),
            al_sym("i"),
            int64_t{0}
          ),
          sexp(al_sym("$x50"), al_sym("job"), int64_t{56}, al_sym("fn")),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("i"), al_sym("n")),
            sexp(
              al_sym("storex"),
              al_sym("val"),
              sexp(al_sym("i64->ptr"), al_sym("in_a")),
              al_sym("i"),
              int64_t{8},
              int64_t{0},
              sexp(
                al_sym("loadx"),
                al_sym("val"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5})
                ),
                al_sym("i"),
                int64_t{8},
                int64_t{16}
              )
            ),
            sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
          ),
          sexp(al_sym("call-void"), "rt_w2p_pool_run_l0", al_sym("job")),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("out_a"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{40}
              ),
              al_sym("local_out"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{1008}))
            ),
            sexp(
              al_sym("memcpy"),
              sexp(al_sym("i64->ptr"), al_sym("local_out")),
              sexp(al_sym("i64->ptr"), al_sym("out_a")),
              sexp(al_sym("shl"), al_sym("n"), int64_t{3})
            ),
            sexp(al_sym("call-void"), "rt_w2p_tc_lock_clr", int64_t{4}),
            sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("l0lk")),
            sexp(
              al_sym("call-void"),
              "rt_w2p_pool_check_traps",
              al_sym("local_out"),
              al_sym("n"),
              int64_t{0},
              int64_t{0},
              int64_t{0}
            ),
            sexp(
              al_sym("ret"),
              sexp(al_sym("call"), "rt_w2p_pmap_vec_dec_direct", al_sym("local_out"), al_sym("n"))
            )
          )
        ),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("nw"),
            sexp(al_sym("call"), "rt_w2p_pool_chunk_workers"),
            al_sym("nchunks"),
            sexp(al_sym("shl"), sexp(al_sym("+"), al_sym("nw"), int64_t{1}), int64_t{1}),
            al_sym("job"),
            sexp(
              al_sym("call"),
              "rt_w2p_pool_prep_job",
              int64_t{3},
              al_sym("nchunks"),
              al_sym("l0lk")
            ),
            al_sym("in_a"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{32}
            ),
            al_sym("c"),
            int64_t{0},
            al_sym("prev"),
            int64_t{0}
          ),
          sexp(al_sym("$x50"), al_sym("job"), int64_t{56}, al_sym("fn")),
          sexp(al_sym("$x50"), al_sym("job"), int64_t{24}, al_sym("v")),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("c"), al_sym("nchunks")),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("hi"),
                  al_sym("i64"),
                  sexp(
                    al_sym("udiv"),
                    sexp(al_sym("*"), sexp(al_sym("+"), al_sym("c"), int64_t{1}), al_sym("n")),
                    al_sym("nchunks")
                  )
                )
              ),
              sexp(
                al_sym("storex"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("in_a")),
                al_sym("c"),
                int64_t{8},
                int64_t{0},
                sexp(al_sym("$x28"), al_sym("prev"), int64_t{32}, al_sym("hi"))
              ),
              sexp(al_sym("set!"), al_sym("prev"), al_sym("hi"))
            ),
            sexp(al_sym("set!"), al_sym("c"), sexp(al_sym("+"), al_sym("c"), int64_t{1}))
          ),
          sexp(al_sym("call-void"), "rt_w2p_pool_run_l0", al_sym("job")),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("out_a"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{40}
              ),
              al_sym("local_out"),
              sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{256}))
            ),
            sexp(
              al_sym("memcpy"),
              sexp(al_sym("i64->ptr"), al_sym("local_out")),
              sexp(al_sym("i64->ptr"), al_sym("out_a")),
              sexp(al_sym("shl"), al_sym("nchunks"), int64_t{3})
            ),
            sexp(al_sym("call-void"), "rt_w2p_tc_lock_clr", int64_t{4}),
            sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("l0lk")),
            sexp(
              al_sym("call-void"),
              "rt_w2p_pool_check_traps",
              al_sym("local_out"),
              al_sym("nchunks"),
              int64_t{0},
              int64_t{0},
              int64_t{0}
            ),
            sexp(
              al_sym("ret"),
              sexp(
                al_sym("call"),
                "rt_w2p_pmap_vec_dec_chunks",
                al_sym("local_out"),
                al_sym("nchunks"),
                al_sym("n")
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("out"),
          al_sym("val"),
          sexp(al_sym("call"), "rt_w2p_alloc_vec_nil", al_sym("n"))
        ),
        sexp(al_sym("i"), al_sym("i64"), int64_t{0}),
        sexp(
          al_sym("av"),
          al_sym("val"),
          sexp(al_sym("call"), "rt_w2p_alloc_vec_nil", int64_t{1})
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("i"), al_sym("n")),
        sexp(al_sym("call-void"), "rt_w1s_sb_tick"),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("el"),
              al_sym("val"),
              sexp(
                al_sym("loadx"),
                al_sym("val"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("v")), int64_t{5})
                ),
                al_sym("i"),
                int64_t{8},
                int64_t{16}
              )
            )
          ),
          sexp(
            al_sym("call-void"),
            "rt_rem_slot",
            sexp(
              al_sym("+"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("av")), int64_t{5}),
              int64_t{16}
            ),
            sexp(al_sym("val->i64"), al_sym("el"))
          ),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("rv"),
                al_sym("val"),
                sexp(al_sym("call"), "rt_call_clo_task_vec", al_sym("fn"), al_sym("av"))
              )
            ),
            sexp(
              al_sym("call-void"),
              "rt_rem_slot",
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{5}),
                sexp(al_sym("+"), int64_t{16}, sexp(al_sym("*"), al_sym("i"), int64_t{8}))
              ),
              sexp(al_sym("val->i64"), al_sym("rv"))
            )
          )
        ),
        sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
      ),
      sexp(al_sym("ret"), al_sym("out"))
    )
  )))))), sexp(
    al_sym("routine"),
    "rt_w2p_pool_rec_set",
    sexp(sexp(al_sym("$x7"), al_sym("arr"), al_sym("m"))),
    al_sym("->"),
    nullptr,
    sexp(al_sym("attrs"), al_sym("noguard")),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("tc"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("base")))),
      sexp(
        al_sym("$x45"),
        sexp(al_sym("+"), al_sym("tc"), int64_t{69656}),
        int64_t{0},
        int64_t{0}
      ),
      sexp(
        al_sym("$x45"),
        sexp(al_sym("+"), al_sym("tc"), int64_t{69664}),
        int64_t{0},
        int64_t{0}
      ),
      sexp(
        al_sym("$x45"),
        sexp(al_sym("+"), al_sym("tc"), int64_t{69672}),
        int64_t{0},
        al_sym("arr")
      ),
      sexp(
        al_sym("$x45"),
        sexp(al_sym("+"), al_sym("tc"), int64_t{69680}),
        int64_t{0},
        al_sym("m")
      ),
      sexp(
        al_sym("$x45"),
        sexp(al_sym("+"), al_sym("tc"), int64_t{69688}),
        int64_t{0},
        int64_t{0}
      )
    )
  ), sexp(
    al_sym("routine"),
    "rt_w2p_pool_dec_par_p",
    sexp(sexp(al_sym("e"), al_sym("i64"))),
    al_sym("i64"),
    sexp(
      al_sym("if"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("e"), int64_t{7}), int64_t{1}),
      sexp(al_sym("ret"), int64_t{0})
    ),
    sexp(
      al_sym("$x9"),
      sexp(al_sym("msg"), sexp(al_sym("and"), al_sym("e"), int64_t{-8})),
      sexp(
        al_sym("$x12"),
        sexp(al_sym("$x6"), al_sym("msg"), int64_t{40}),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("ret"),
        sexp(
          al_sym("select"),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("msg")),
              int64_t{32}
            ),
            int64_t{0}
          ),
          int64_t{1},
          int64_t{0}
        )
      )
    )
  ));
}

/// Compact Wave 2 parallel work-stealing pool routines (part 16).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_16() {
  return sexp(
    sexp(
      al_sym("routine"),
      "rt_w2p_pool_decode_par",
      sexp(sexp(al_sym("$x7"), al_sym("arr"), al_sym("m"))),
      al_sym("->"),
      sexp(al_sym("i64")),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("<"),
          sexp(
            al_sym("load-acq"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_nworkers")),
            int64_t{0}
          ),
          int64_t{2}
        ),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("total"),
          int64_t{0},
          al_sym("k"),
          int64_t{0},
          al_sym("l0lk"),
          sexp(al_sym("sym-addr"), "rt_pool_l0_lock")
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("k"), al_sym("m")),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("e"),
              sexp(
                al_sym("loadx"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("arr")),
                al_sym("k"),
                int64_t{8},
                int64_t{0}
              )
            ),
            sexp(
              al_sym("$x12"),
              sexp(al_sym("call"), "rt_w2p_pool_dec_par_p", al_sym("e")),
              sexp(
                al_sym("$x23"),
                al_sym("total"),
                sexp(al_sym("$x6"), sexp(al_sym("and"), al_sym("e"), int64_t{-8}), int64_t{32})
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(al_sym("u<"), al_sym("total"), int64_t{65536}),
            sexp(al_sym("u>"), al_sym("total"), int64_t{536870912})
          ),
          sexp(al_sym("ret"), int64_t{0})
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
          sexp(
            al_sym("cas"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("l0lk")),
            int64_t{0},
            int64_t{0},
            int64_t{1}
          ),
          sexp(al_sym("if"), sexp(al_sym("not"), al_sym("ok")), sexp(al_sym("ret"), int64_t{0}))
        ),
        sexp(al_sym("call-void"), "rt_w2p_tc_lock_set", int64_t{4}),
        sexp(
          al_sym("$x8"),
          sexp(
            al_sym("base"),
            sexp(al_sym("call"), "rt_alloc", al_sym("total")),
            al_sym("job"),
            sexp(al_sym("call"), "rt_w2p_pool_prep_job", int64_t{5}, al_sym("m"), al_sym("l0lk")),
            al_sym("in_a"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{32}
            ),
            al_sym("out_a"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), al_sym("job")),
              int64_t{40}
            ),
            al_sym("off"),
            al_sym("base")
          ),
          sexp(al_sym("set!"), al_sym("k"), int64_t{0}),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("k"), al_sym("m")),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("e"),
                sexp(
                  al_sym("loadx"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("arr")),
                  al_sym("k"),
                  int64_t{8},
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("$x12"),
                sexp(al_sym("call"), "rt_w2p_pool_dec_par_p", al_sym("e")),
                sexp(
                  al_sym("progn"),
                  sexp(
                    al_sym("storex"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("in_a")),
                    al_sym("k"),
                    int64_t{8},
                    int64_t{0},
                    sexp(al_sym("and"), al_sym("e"), int64_t{-8})
                  ),
                  sexp(
                    al_sym("storex"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("out_a")),
                    al_sym("k"),
                    int64_t{8},
                    int64_t{0},
                    al_sym("off")
                  ),
                  sexp(
                    al_sym("$x23"),
                    al_sym("off"),
                    sexp(al_sym("$x6"), sexp(al_sym("and"), al_sym("e"), int64_t{-8}), int64_t{32})
                  )
                ),
                sexp(
                  al_sym("storex"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("in_a")),
                  al_sym("k"),
                  int64_t{8},
                  int64_t{0},
                  int64_t{0}
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
          ),
          sexp(al_sym("call-void"), "rt_w2p_pool_run_l0", al_sym("job")),
          sexp(al_sym("call-void"), "rt_w2p_tc_lock_clr", int64_t{4}),
          sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("l0lk")),
          sexp(al_sym("ret"), al_sym("base"))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_pool_dec_at",
      sexp(sexp(al_sym("$x7"), al_sym("e"), al_sym("dst"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(
        al_sym("$x8"),
        sexp(
          al_sym("msg"),
          sexp(al_sym("and"), al_sym("e"), int64_t{-8}),
          al_sym("root"),
          sexp(al_sym("$x6"), al_sym("msg"), int64_t{24})
        ),
        sexp(al_sym("call-void"), "rt_w2p_msg_free", al_sym("msg")),
        sexp(
          al_sym("$x14"),
          sexp(
            al_sym("and"),
            sexp(al_sym("<"), al_sym("root"), int64_t{0}),
            sexp(al_sym("!="), sexp(al_sym("and"), al_sym("root"), int64_t{7}), int64_t{0})
          ),
          sexp(
            al_sym("i64->val"),
            sexp(
              al_sym("+"),
              al_sym("root"),
              sexp(al_sym("xor"), al_sym("dst"), int64_t{-9223372036854775807LL-1})
            )
          )
        ),
        sexp(al_sym("ret"), sexp(al_sym("i64->val"), al_sym("root")))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_pmap_vec_dec_direct",
      sexp(sexp(al_sym("$x7"), al_sym("arr"), al_sym("n"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w2p_pool_rec_set", al_sym("arr"), al_sym("n")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("out"),
            al_sym("val"),
            sexp(al_sym("call"), "rt_w2p_alloc_vec_nil", al_sym("n"))
          ),
          sexp(
            al_sym("$x2"),
            al_sym("off"),
            sexp(al_sym("call"), "rt_w2p_pool_decode_par", al_sym("arr"), al_sym("n")),
            al_sym("k"),
            int64_t{0}
          )
        ),
        sexp(
          al_sym("$x12"),
          al_sym("off"),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("k"), al_sym("n")),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("e"),
                sexp(
                  al_sym("loadx"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("arr")),
                  al_sym("k"),
                  int64_t{8},
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("$x12"),
                sexp(al_sym("call"), "rt_w2p_pool_dec_par_p", al_sym("e")),
                sexp(
                  al_sym("$x9"),
                  sexp(
                    al_sym("sz"),
                    sexp(al_sym("$x6"), sexp(al_sym("and"), al_sym("e"), int64_t{-8}), int64_t{32})
                  ),
                  sexp(
                    al_sym("storex"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("arr")),
                    al_sym("k"),
                    int64_t{8},
                    int64_t{0},
                    int64_t{5}
                  ),
                  sexp(
                    al_sym("let"),
                    sexp(
                      sexp(
                        al_sym("dv"),
                        al_sym("val"),
                        sexp(al_sym("call"), "rt_w2p_pool_dec_at", al_sym("e"), al_sym("off"))
                      )
                    ),
                    sexp(
                      al_sym("call-void"),
                      "rt_rem_slot",
                      sexp(
                        al_sym("+"),
                        sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{5}),
                        sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("k"), int64_t{3}))
                      ),
                      sexp(al_sym("val->i64"), al_sym("dv"))
                    )
                  ),
                  sexp(al_sym("$x23"), al_sym("off"), al_sym("sz"))
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
          )
        ),
        sexp(al_sym("set!"), al_sym("k"), int64_t{0}),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("k"), al_sym("n")),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("e"),
              sexp(
                al_sym("loadx"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("arr")),
                al_sym("k"),
                int64_t{8},
                int64_t{0}
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("e"), int64_t{5}),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("dv"),
                    al_sym("val"),
                    sexp(al_sym("call"), "rt_w2p_pool_dec_out", al_sym("e"), int64_t{0})
                  )
                ),
                sexp(
                  al_sym("storex"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("arr")),
                  al_sym("k"),
                  int64_t{8},
                  int64_t{0},
                  int64_t{5}
                ),
                sexp(
                  al_sym("call-void"),
                  "rt_rem_slot",
                  sexp(
                    al_sym("+"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{5}),
                    sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("k"), int64_t{3}))
                  ),
                  sexp(al_sym("val->i64"), al_sym("dv"))
                )
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
        ),
        sexp(al_sym("call"), "rt_w2p_pool_rec_clear"),
        sexp(al_sym("ret"), al_sym("out"))
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_pmap_vec_put_chunk",
      sexp(
        sexp(al_sym("out"), al_sym("val")),
        sexp(al_sym("subv"), al_sym("val")),
        sexp(al_sym("lo"), al_sym("i64"))
      ),
      al_sym("->"),
      nullptr,
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("sn"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("subv")), int64_t{5})
            ),
            int64_t{8}
          ),
          al_sym("si"),
          int64_t{0}
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("si"), al_sym("sn")),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("el"),
                al_sym("val"),
                sexp(
                  al_sym("loadx"),
                  al_sym("val"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("subv")), int64_t{5})
                  ),
                  al_sym("si"),
                  int64_t{8},
                  int64_t{16}
                )
              )
            ),
            sexp(
              al_sym("call-void"),
              "rt_rem_slot",
              sexp(
                al_sym("+"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{5}),
                sexp(
                  al_sym("+"),
                  int64_t{16},
                  sexp(al_sym("shl"), sexp(al_sym("+"), al_sym("lo"), al_sym("si")), int64_t{3})
                )
              ),
              sexp(al_sym("val->i64"), al_sym("el"))
            )
          ),
          sexp(al_sym("set!"), al_sym("si"), sexp(al_sym("+"), al_sym("si"), int64_t{1}))
        )
      )
    ),
    sexp(
      al_sym("routine"),
      "rt_w2p_pmap_vec_dec_chunks",
      sexp(sexp(al_sym("$x7"), al_sym("arr"), al_sym("nchunks"), al_sym("n"))),
      al_sym("->"),
      sexp(al_sym("val")),
      sexp(al_sym("call-void"), "rt_w2p_pool_rec_set", al_sym("arr"), al_sym("nchunks")),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("out"),
            al_sym("val"),
            sexp(al_sym("call"), "rt_w2p_alloc_vec_nil", al_sym("n"))
          ),
          sexp(
            al_sym("$x2"),
            al_sym("off"),
            sexp(al_sym("call"), "rt_w2p_pool_decode_par", al_sym("arr"), al_sym("nchunks")),
            al_sym("ci"),
            int64_t{0}
          )
        ),
        sexp(
          al_sym("$x12"),
          al_sym("off"),
          sexp(
            al_sym("while"),
            sexp(al_sym("<"), al_sym("ci"), al_sym("nchunks")),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("e"),
                sexp(
                  al_sym("loadx"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("arr")),
                  al_sym("ci"),
                  int64_t{8},
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("$x12"),
                sexp(al_sym("call"), "rt_w2p_pool_dec_par_p", al_sym("e")),
                sexp(
                  al_sym("$x9"),
                  sexp(
                    al_sym("sz"),
                    sexp(al_sym("$x6"), sexp(al_sym("and"), al_sym("e"), int64_t{-8}), int64_t{32})
                  ),
                  sexp(
                    al_sym("storex"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("arr")),
                    al_sym("ci"),
                    int64_t{8},
                    int64_t{0},
                    int64_t{5}
                  ),
                  sexp(
                    al_sym("let"),
                    sexp(
                      sexp(
                        al_sym("subv"),
                        al_sym("val"),
                        sexp(al_sym("call"), "rt_w2p_pool_dec_at", al_sym("e"), al_sym("off"))
                      )
                    ),
                    sexp(
                      al_sym("call-void"),
                      "rt_w2p_pmap_vec_put_chunk",
                      al_sym("out"),
                      al_sym("subv"),
                      sexp(al_sym("udiv"), sexp(al_sym("*"), al_sym("ci"), al_sym("n")), al_sym("nchunks"))
                    )
                  ),
                  sexp(al_sym("$x23"), al_sym("off"), al_sym("sz"))
                )
              )
            ),
            sexp(al_sym("set!"), al_sym("ci"), sexp(al_sym("+"), al_sym("ci"), int64_t{1}))
          )
        ),
        sexp(al_sym("set!"), al_sym("ci"), int64_t{0}),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("ci"), al_sym("nchunks")),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("e"),
              sexp(
                al_sym("loadx"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("arr")),
                al_sym("ci"),
                int64_t{8},
                int64_t{0}
              )
            ),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("e"), int64_t{5}),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("subv"),
                    al_sym("val"),
                    sexp(al_sym("call"), "rt_w2p_pool_dec_out", al_sym("e"), int64_t{0})
                  )
                ),
                sexp(
                  al_sym("storex"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("arr")),
                  al_sym("ci"),
                  int64_t{8},
                  int64_t{0},
                  int64_t{5}
                ),
                sexp(
                  al_sym("call-void"),
                  "rt_w2p_pmap_vec_put_chunk",
                  al_sym("out"),
                  al_sym("subv"),
                  sexp(al_sym("udiv"), sexp(al_sym("*"), al_sym("ci"), al_sym("n")), al_sym("nchunks"))
                )
              )
            )
          ),
          sexp(al_sym("set!"), al_sym("ci"), sexp(al_sym("+"), al_sym("ci"), int64_t{1}))
        ),
        sexp(al_sym("call"), "rt_w2p_pool_rec_clear"),
        sexp(al_sym("ret"), al_sym("out"))
      )
    )
  );
}

/// Compact Wave 2 parallel work-stealing pool routines (sub-part 17.1).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_17_s1() {
  return xa_std_parse_lisp("$x9(is_list 0 n 0 wx(val->i64 xs))(if(==(and wx 7)1)(let((cur val xs))(set! is_list 1)(while(!=(val->i64 cur)7)(if(!=(and(val->i64 cur)7)1)(progn(call-void\"rt_err_pair\")(ret(nil))))(set! n(+ n 1))(set! cur(load val(i64->ptr(-(val->i64 cur)1))16))))(if(==(and wx 7)5)($x9(sub(and(load i64(i64->ptr(- wx 5))0)248))(if(or(== sub 104)(== sub 136)(== sub 56)(== sub 88)(== sub 184)(== sub 248))(set! n(load i64(i64->ptr(- wx 5))8))(progn(call-void\"rt_err_type\")(ret(nil)))))(progn(call-void\"rt_err_type\")(ret(nil)))))(if(== n 0)(ret init))(impl(wasm32(let*(($x2 k0(shr n 5)nchunks(if(< k0 1)1(if(> k0 4096)4096 k0))c 0 idx 0)(cur val xs)(total val init))(while(< c nchunks)(let((hi i64(udiv(*(+ c 1)n)nchunks))(cacc val init))(while(< idx hi)(let((el val(nil)))(if(!= is_list 0)(progn(set! el(load val(i64->ptr(-(val->i64 cur)1))8))(set! cur(load val(i64->ptr(-(val->i64 cur)1))16)))(set! el(call\"rt_w2p_coll_elem\"xs idx)))(let((mv val(if(==(tc-load arena-depth)0)(call-clo map_fn el)(call\"rt_w2p_wasm_call1\"map_fn el))))(set! cacc(if(==(tc-load arena-depth)0)(call-clo combine cacc mv)(call\"rt_w2p_wasm_call2\"combine cacc mv)))))(set! idx(+ idx 1)))(if(== c 0)($x10 total cacc total(if(==(tc-load arena-depth)0)(call-clo combine total cacc)(call\"rt_w2p_wasm_call2\"combine total cacc)))))(set! c(+ c 1)))(ret total)))(portable($x8(k0(shr n 5)nchunks(if(< k0 1)1(if(> k0 4096)4096 k0))use_pool 0 l0lk(sym-addr\"rt_pool_l0_lock\"))($x11(and(!=(tc-load sandbox)2)(!=(tc-load non-main)2)(>= nchunks 2)(==(call\"rt_w2p_in_jit_call_p\")0))(call-void\"rt_w2p_enter_multicore\")(call-void\"rt_pool_ensure_init\")(if(>(load-acq i64(i64->ptr(sym-addr\"rt_pool_nworkers\"))0)0)(let-mv((old i64)(ok b1))(cas i64(i64->ptr l0lk)0 0 1)($x11 ok(call-void\"rt_w2p_tc_lock_set\"4)(set! use_pool 1)))))($x12 use_pool(let((coll val xs))(if(!= is_list 0)(let((v val(call\"rt_w2p_alloc_vec_nil\"n))(c2 val xs)(i i64 0))(while(< i n)(let((hd val(load val(i64->ptr(-(val->i64 c2)1))8))(tl val(load val(i64->ptr(-(val->i64 c2)1))16)))(storex val(i64->ptr(-(val->i64 v)5))i 8 16 hd)(set! c2 tl))(set! i(+ i 1)))(set! coll v)))($x8(ctx(ptr->i64(alloca 24))job(call\"rt_w2p_pool_prep_job\"4 nchunks l0lk)in_a(load i64(i64->ptr job)32)c 0 prev 0)($x50 ctx 0 coll)($x50 ctx 8 combine)($x50 ctx 16 init)($x45 job 24 ctx)($x50 job 56 map_fn)(while(< c nchunks)(let((hi i64(udiv(*(+ c 1)n)nchunks)))(storex i64(i64->ptr in_a)c 8 0($x28 prev 32 hi))(set! prev hi))(set! c(+ c 1)))(call-void\"rt_w2p_pool_run_l0\"job)($x8(out_a(load i64(i64->ptr job)40)mbytes(load i64(i64->ptr job)48)local_out(ptr->i64(alloca 1008))res_arr out_a)($x13 mbytes(progn(memcpy(i64->ptr local_out)(i64->ptr out_a)(shl nchunks 3))(set! res_arr local_out)))(call-void\"rt_w2p_tc_lock_clr\"4)(call-void\"rt_spin_unlock\"l0lk)(let((tc0 i64(tc-load base)))($x45(+ tc0 69656)0($x12 mbytes job 0))($x45(+ tc0 69664)0 mbytes)($x45(+ tc0 69672)0 res_arr)($x45(+ tc0 69680)0 nchunks)($x45(+ tc0 69688)0 0))(let((cvec val(call\"rt_w2p_alloc_vec_nil\"nchunks))($x2 ci 0 errj -1)(err_msg val(nil)))(while(< ci nchunks)($x11(==(and(load-acq i64(i64->ptr(+ res_arr(shl ci 3)))0)7)3)(set! errj ci)(break))(let((dv val(call\"rt_w2p_pool_dec_out\"(loadx i64(i64->ptr res_arr)ci 8 0)0)))(storex i64(i64->ptr res_arr)ci 8 0 0)($x45(+(tc-load base)69688)0(+ ci 1))(call-void\"rt_rem_slot\"(+(-(val->i64 cvec)5)(+ 16(* ci 8)))(val->i64 dv)))(set! ci(+ ci 1)))(if(< errj 0)(progn($x12 mbytes(sys-void munmap job mbytes))(let((_clr i64(call\"rt_w2p_pool_rec_clear\")))(set! _clr 0)))(set! err_msg(call\"rt_w2p_pfold_take_err\"res_arr errj nchunks mbytes job)))(let((acc val(load val(i64->ptr(-(val->i64 cvec)5))16))(av2 val(call\"rt_w2p_alloc_vec_nil\"2))($x2 k 1 kend(if(< errj 0)nchunks errj)))(while(< k kend)(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)16)(val->i64 acc))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)24)(val->i64(loadx val(i64->ptr(-(val->i64 cvec)5))k 8 16)))(set! acc(call\"rt_call_clo_task_vec\"combine av2))(set! k(+ k 1)))(if(>= errj 0)(let((emsg val(if(==(and(val->i64 err_msg)7)2)err_msg(call\"rt_b_format_sexp\"err_msg)))(av ptr(alloca 8)))(store val av 0 emsg)(call-void\"rt_b_error\"1 av)))(ret acc)))))))(let(($x2 c 0 idx 0)(cur val xs)(total val init)(av1 val(call\"rt_w2p_alloc_vec_nil\"1))(av2 val(call\"rt_w2p_alloc_vec_nil\"2)))(while(< c nchunks)(let((hi i64(udiv(*(+ c 1)n)nchunks))(cacc val init))(while(< idx hi)(call-void\"rt_w1s_sb_tick\")(let((el val(nil)))(if(!= is_list 0)(progn(set! el(load val(i64->ptr(-(val->i64 cur)1))8))(set! cur(load val(i64->ptr(-(val->i64 cur)1))16)))(set! el(call\"rt_w2p_coll_elem\"xs idx)))(call-void\"rt_rem_slot\"(+(-(val->i64 av1)5)16)(val->i64 el))(let((mv val(call\"rt_call_clo_task_vec\"map_fn av1)))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)16)(val->i64 cacc))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)24)(val->i64 mv))(set! cacc(call\"rt_call_clo_task_vec\"combine av2))))(set! idx(+ idx 1)))(if(== c 0)(set! total cacc)(progn(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)16)(val->i64 total))(call-void\"rt_rem_slot\"(+(-(val->i64 av2)5)24)(val->i64 cacc))(set! total(call\"rt_call_clo_task_vec\"combine av2)))))(set! c(+ c 1)))(ret total)))))");
}

/// Compact Wave 2 parallel work-stealing pool routines (part 17).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_17() {
  return al_list(
    al_append(sexp(
      al_sym("routine"),
      "rt_b_pfold",
      sexp(
        sexp(al_sym("map_fn"), al_sym("val")),
        sexp(al_sym("combine"), al_sym("val")),
        sexp(al_sym("init"), al_sym("val")),
        sexp(al_sym("xs"), al_sym("val"))
      ),
      al_sym("->"),
      sexp(al_sym("val"))
    ), al_list(
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(
            al_sym("!="),
            sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("map_fn")), int64_t{7}),
            int64_t{4}
          ),
          sexp(
            al_sym("!="),
            sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("combine")), int64_t{7}),
            int64_t{4}
          )
        ),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_err_notfn"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("impl"),
        sexp(al_sym("wasm32"), sexp(al_sym("progn"))),
        sexp(
          al_sym("portable"),
          sexp(
            al_sym("call-void"),
            "rt_ext_bytes_prescan_no_host",
            sexp(al_sym("val->i64"), al_sym("map_fn"))
          ),
          sexp(
            al_sym("call-void"),
            "rt_ext_bytes_prescan_no_host",
            sexp(al_sym("val->i64"), al_sym("combine"))
          ),
          sexp(
            al_sym("call-void"),
            "rt_ext_bytes_prescan_no_host",
            sexp(al_sym("val->i64"), al_sym("init"))
          ),
          sexp(
            al_sym("call-void"),
            "rt_ext_bytes_prescan_no_host",
            sexp(al_sym("val->i64"), al_sym("xs"))
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), sexp(al_sym("val->i64"), al_sym("xs")), int64_t{7}),
        sexp(al_sym("ret"), al_sym("init"))
      ),
      xa_air_rt_w2p_pool_g_17_s1()
    ))
  );
}

/// Compact Wave 2 parallel work-stealing pool routines (part 18).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_18() {
  return sexp(sexp(al_sym("routine"), "rt_b_par_run", sexp(sexp(al_sym("thunks"), al_sym("val"))), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("let"), sexp(sexp(al_sym("wt"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("thunks")))), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("wt"), int64_t{7}), int64_t{5}),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("and"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wt"), int64_t{5})),
            int64_t{0}
          ),
          int64_t{248}
        ),
        int64_t{104}
      )
    ),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_err_type"),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(
    al_sym("impl"),
    sexp(al_sym("wasm32"), sexp(al_sym("progn"))),
    sexp(
      al_sym("portable"),
      sexp(al_sym("call-void"), "rt_ext_bytes_prescan_no_host", al_sym("wt"))
    )
  ), sexp(al_sym("$x9"), sexp(
    al_sym("n"),
    sexp(
      al_sym("load"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("wt"), int64_t{5})),
      int64_t{8}
    ),
    al_sym("i"),
    int64_t{0}
  ), sexp(
    al_sym("while"),
    sexp(al_sym("<"), al_sym("i"), al_sym("n")),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("th"),
          al_sym("val"),
          sexp(
            al_sym("loadx"),
            al_sym("val"),
            sexp(
              al_sym("i64->ptr"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("thunks")), int64_t{5})
            ),
            al_sym("i"),
            int64_t{8},
            int64_t{16}
          )
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("!="),
          sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("th")), int64_t{7}),
          int64_t{4}
        ),
        sexp(
          al_sym("progn"),
          sexp(al_sym("call-void"), "rt_err_notfn"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      )
    ),
    sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("+"), al_sym("i"), int64_t{1}))
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("n"), int64_t{0}),
    sexp(al_sym("ret"), sexp(al_sym("call"), "rt_w2p_alloc_vec_nil", int64_t{0}))
  ), sexp(al_sym("impl"), sexp(
    al_sym("wasm32"),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("out"),
          al_sym("val"),
          sexp(al_sym("call"), "rt_w2p_alloc_vec_nil", al_sym("n"))
        ),
        sexp(al_sym("k"), al_sym("i64"), int64_t{0})
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("k"), al_sym("n")),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("th"),
              al_sym("val"),
              sexp(
                al_sym("loadx"),
                al_sym("val"),
                sexp(
                  al_sym("i64->ptr"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("thunks")), int64_t{5})
                ),
                al_sym("k"),
                int64_t{8},
                int64_t{16}
              )
            ),
            sexp(
              al_sym("rv"),
              al_sym("val"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("arena-depth")), int64_t{0}),
                sexp(al_sym("call-clo"), al_sym("th")),
                sexp(al_sym("call"), "rt_w2p_wasm_call0", al_sym("th"))
              )
            )
          ),
          sexp(
            al_sym("call-void"),
            "rt_rem_slot",
            sexp(
              al_sym("+"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{5}),
              sexp(al_sym("+"), int64_t{16}, sexp(al_sym("shl"), al_sym("k"), int64_t{3}))
            ),
            sexp(al_sym("val->i64"), al_sym("rv"))
          )
        ),
        sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
      ),
      sexp(al_sym("ret"), al_sym("out"))
    )
  ), sexp(al_sym("portable"), sexp(al_sym("if"), sexp(
    al_sym("and"),
    sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
    sexp(al_sym(">"), al_sym("n"), int64_t{1}),
    sexp(al_sym("=="), sexp(al_sym("call"), "rt_w2p_in_jit_call_p"), int64_t{0})
  ), sexp(al_sym("if"), sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("non-main")), int64_t{2}), sexp(
    al_sym("$x9"),
    sexp(al_sym("l0lk"), sexp(al_sym("sym-addr"), "rt_pool_l0_lock")),
    sexp(al_sym("call-void"), "rt_w2p_enter_multicore"),
    sexp(al_sym("call-void"), "rt_pool_ensure_init"),
    sexp(
      al_sym("if"),
      sexp(
        al_sym(">"),
        sexp(
          al_sym("load-acq"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_nworkers")),
          int64_t{0}
        ),
        int64_t{0}
      ),
      sexp(
        al_sym("let-mv"),
        sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
        sexp(
          al_sym("cas"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("l0lk")),
          int64_t{0},
          int64_t{0},
          int64_t{1}
        ),
        sexp(
          al_sym("$x11"),
          al_sym("ok"),
          sexp(al_sym("call-void"), "rt_w2p_tc_lock_set", int64_t{4}),
          sexp(
            al_sym("$x8"),
            sexp(
              al_sym("job"),
              sexp(al_sym("call"), "rt_w2p_pool_prep_job", int64_t{1}, al_sym("n"), al_sym("l0lk")),
              al_sym("in_a"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("job")),
                int64_t{32}
              ),
              al_sym("k"),
              int64_t{0}
            ),
            sexp(
              al_sym("while"),
              sexp(al_sym("<"), al_sym("k"), al_sym("n")),
              sexp(
                al_sym("storex"),
                al_sym("val"),
                sexp(al_sym("i64->ptr"), al_sym("in_a")),
                al_sym("k"),
                int64_t{8},
                int64_t{0},
                sexp(
                  al_sym("loadx"),
                  al_sym("val"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("thunks")), int64_t{5})),
                  al_sym("k"),
                  int64_t{8},
                  int64_t{16}
                )
              ),
              sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
            ),
            sexp(al_sym("call-void"), "rt_w2p_pool_run_l0", al_sym("job")),
            sexp(
              al_sym("$x8"),
              sexp(
                al_sym("out_a"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{40}
                ),
                al_sym("mbytes"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("job")),
                  int64_t{48}
                ),
                al_sym("local_out"),
                sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{1008})),
                al_sym("res_arr"),
                al_sym("out_a")
              ),
              sexp(
                al_sym("$x13"),
                al_sym("mbytes"),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("memcpy"), sexp(al_sym("i64->ptr"), al_sym("local_out")), sexp(al_sym("i64->ptr"), al_sym("out_a")), sexp(al_sym("shl"), al_sym("n"), int64_t{3})),
                  sexp(al_sym("set!"), al_sym("res_arr"), al_sym("local_out"))
                )
              ),
              sexp(al_sym("call-void"), "rt_w2p_tc_lock_clr", int64_t{4}),
              sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("l0lk")),
              sexp(
                al_sym("call-void"),
                "rt_w2p_pool_check_traps",
                al_sym("res_arr"),
                al_sym("n"),
                sexp(al_sym("$x12"), al_sym("mbytes"), int64_t{1}, int64_t{0}),
                al_sym("job"),
                int64_t{0}
              ),
              sexp(
                al_sym("let"),
                sexp(sexp(al_sym("tc0"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("base")))),
                sexp(
                  al_sym("$x45"),
                  sexp(al_sym("+"), al_sym("tc0"), int64_t{69656}),
                  int64_t{0},
                  sexp(al_sym("$x12"), al_sym("mbytes"), al_sym("job"), int64_t{0})
                ),
                sexp(
                  al_sym("$x45"),
                  sexp(al_sym("+"), al_sym("tc0"), int64_t{69664}),
                  int64_t{0},
                  al_sym("mbytes")
                ),
                sexp(
                  al_sym("$x45"),
                  sexp(al_sym("+"), al_sym("tc0"), int64_t{69672}),
                  int64_t{0},
                  al_sym("res_arr")
                ),
                sexp(
                  al_sym("$x45"),
                  sexp(al_sym("+"), al_sym("tc0"), int64_t{69680}),
                  int64_t{0},
                  al_sym("n")
                ),
                sexp(
                  al_sym("$x45"),
                  sexp(al_sym("+"), al_sym("tc0"), int64_t{69688}),
                  int64_t{0},
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(al_sym("out"), al_sym("val"), sexp(al_sym("call"), "rt_w2p_alloc_vec_nil", al_sym("n"))),
                  sexp(al_sym("m"), al_sym("i64"), int64_t{0})
                ),
                sexp(
                  al_sym("while"),
                  sexp(al_sym("<"), al_sym("m"), al_sym("n")),
                  sexp(al_sym("let"), sexp(sexp(al_sym("dv"), al_sym("val"), sexp(al_sym("call"), "rt_w2p_pool_dec_out", sexp(al_sym("loadx"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("res_arr")), al_sym("m"), int64_t{8}, int64_t{0}), int64_t{0}))), sexp(al_sym("storex"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("res_arr")), al_sym("m"), int64_t{8}, int64_t{0}, int64_t{0}), sexp(al_sym("$x45"), sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{69688}), int64_t{0}, sexp(al_sym("+"), al_sym("m"), int64_t{1})), sexp(al_sym("call-void"), "rt_rem_slot", sexp(al_sym("+"), sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{5}), sexp(al_sym("+"), int64_t{16}, sexp(al_sym("*"), al_sym("m"), int64_t{8}))), sexp(al_sym("val->i64"), al_sym("dv")))),
                  sexp(al_sym("set!"), al_sym("m"), sexp(al_sym("+"), al_sym("m"), int64_t{1}))
                ),
                sexp(
                  al_sym("$x12"),
                  al_sym("mbytes"),
                  sexp(al_sym("sys-void"), al_sym("munmap"), al_sym("job"), al_sym("mbytes"))
                ),
                sexp(
                  al_sym("let"),
                  sexp(sexp(al_sym("tc1"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("base")))),
                  sexp(al_sym("$x45"), sexp(al_sym("+"), al_sym("tc1"), int64_t{69656}), int64_t{0}, int64_t{0}),
                  sexp(al_sym("$x45"), sexp(al_sym("+"), al_sym("tc1"), int64_t{69664}), int64_t{0}, int64_t{0}),
                  sexp(al_sym("$x45"), sexp(al_sym("+"), al_sym("tc1"), int64_t{69672}), int64_t{0}, int64_t{0}),
                  sexp(al_sym("$x45"), sexp(al_sym("+"), al_sym("tc1"), int64_t{69680}), int64_t{0}, int64_t{0}),
                  sexp(al_sym("$x45"), sexp(al_sym("+"), al_sym("tc1"), int64_t{69688}), int64_t{0}, int64_t{0})
                ),
                sexp(al_sym("ret"), al_sym("out"))
              )
            )
          )
        )
      )
    )
  ), sexp(al_sym("if"), sexp(
    al_sym("and"),
    sexp(
      al_sym("=="),
      sexp(
        al_sym("$x6"),
        sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{69632}),
        int64_t{0}
      ),
      int64_t{0}
    ),
    sexp(al_sym("<="), al_sym("n"), int64_t{16})
  ), sexp(al_sym("$x9"), sexp(al_sym("l1lk"), sexp(al_sym("sym-addr"), "rt_pool_l1_lock")), sexp(al_sym("let-mv"), sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))), sexp(
    al_sym("cas"),
    al_sym("i64"),
    sexp(al_sym("i64->ptr"), al_sym("l1lk")),
    int64_t{0},
    int64_t{0},
    int64_t{1}
  ), sexp(
    al_sym("$x11"),
    al_sym("ok"),
    sexp(al_sym("call-void"), "rt_w2p_tc_lock_set", int64_t{8}),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(al_sym("j1"), al_sym("i64"), sexp(al_sym("sym-addr"), "rt_pool_l1_inline_job")),
        sexp(al_sym("j1p"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("j1"))),
        sexp(
          al_sym("$x2"),
          al_sym("in_a"),
          sexp(al_sym("+"), al_sym("j1"), int64_t{64}),
          al_sym("out_a"),
          sexp(al_sym("+"), al_sym("j1"), int64_t{192}),
          al_sym("save_buf"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{3088})),
          al_sym("local_out"),
          sexp(al_sym("ptr->i64"), sexp(al_sym("alloca"), int64_t{128})),
          al_sym("k"),
          int64_t{0}
        )
      ),
      sexp(
        al_sym("$x3"),
        al_sym("j1p"),
        int64_t{0},
        int64_t{1},
        int64_t{8},
        al_sym("n"),
        int64_t{16},
        int64_t{0},
        int64_t{24},
        int64_t{0},
        int64_t{32},
        al_sym("in_a"),
        int64_t{40},
        al_sym("out_a"),
        int64_t{48},
        int64_t{0}
      ),
      sexp(al_sym("store"), al_sym("val"), al_sym("j1p"), int64_t{56}, sexp(nullptr)),
      sexp(
        al_sym("memset"),
        sexp(al_sym("i64->ptr"), al_sym("out_a")),
        sexp(al_sym("trunc"), al_sym("i8"), int64_t{0}),
        sexp(al_sym("shl"), al_sym("n"), int64_t{3})
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("<"), al_sym("k"), al_sym("n")),
        sexp(
          al_sym("storex"),
          al_sym("val"),
          sexp(al_sym("i64->ptr"), al_sym("in_a")),
          al_sym("k"),
          int64_t{8},
          int64_t{0},
          sexp(
            al_sym("loadx"),
            al_sym("val"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("thunks")), int64_t{5})),
            al_sym("k"),
            int64_t{8},
            int64_t{16}
          )
        ),
        sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
      ),
      sexp(al_sym("call-void"), "rt_w2p_pool_enter_steal", al_sym("save_buf"), int64_t{1}),
      sexp(
        al_sym("$x48"),
        sexp(al_sym("sym-addr"), "rt_pool_l1_done"),
        int64_t{0},
        int64_t{0}
      ),
      sexp(
        al_sym("$x48"),
        sexp(al_sym("sym-addr"), "rt_pool_l1_job"),
        int64_t{0},
        al_sym("j1")
      ),
      sexp(
        al_sym("xadd"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_wake_seq")),
        int64_t{0},
        int64_t{1}
      ),
      sexp(
        al_sym("sys-void"),
        al_sym("futex"),
        sexp(al_sym("sym-addr"), "rt_pool_wake_seq"),
        int64_t{129},
        sexp(
          al_sym("load-acq"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_nworkers")),
          int64_t{0}
        ),
        int64_t{0},
        int64_t{0},
        int64_t{0}
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("=="), int64_t{1}, int64_t{1}),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("idx"),
            sexp(al_sym("xadd"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("j1")), int64_t{16}, int64_t{1})
          ),
          sexp(
            al_sym("if"),
            sexp(al_sym("u>="), al_sym("idx"), al_sym("n")),
            sexp(al_sym("break"))
          ),
          sexp(al_sym("call-void"), "rt_pool_exec_task", al_sym("j1"), al_sym("idx")),
          sexp(
            al_sym("$x9"),
            sexp(al_sym("p1"), sexp(al_sym("xadd"), al_sym("i64"), sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_l1_done")), int64_t{0}, int64_t{1})),
            sexp(al_sym("if"), sexp(al_sym("u>="), sexp(al_sym("+"), al_sym("p1"), int64_t{1}), al_sym("n")), sexp(al_sym("sys-void"), al_sym("futex"), sexp(al_sym("sym-addr"), "rt_pool_l1_done"), int64_t{129}, int64_t{2147483647}, int64_t{0}, int64_t{0}, int64_t{0}))
          )
        )
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("=="), int64_t{1}, int64_t{1}),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("d"),
            sexp(al_sym("load-acq"), al_sym("i64"), sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_l1_done")), int64_t{0})
          ),
          sexp(al_sym("if"), sexp(al_sym("u>="), al_sym("d"), al_sym("n")), sexp(al_sym("break"))),
          sexp(
            al_sym("sys-void"),
            al_sym("futex"),
            sexp(al_sym("sym-addr"), "rt_pool_l1_done"),
            int64_t{128},
            al_sym("d"),
            int64_t{0},
            int64_t{0},
            int64_t{0}
          )
        )
      ),
      sexp(
        al_sym("xchg"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_l1_job")),
        int64_t{0},
        int64_t{0}
      ),
      sexp(
        al_sym("while"),
        sexp(al_sym("=="), int64_t{1}, int64_t{1}),
        sexp(
          al_sym("$x9"),
          sexp(
            al_sym("h"),
            sexp(al_sym("load-acq"), al_sym("i64"), sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_l1_helpers")), int64_t{0})
          ),
          sexp(al_sym("if"), sexp(al_sym("=="), al_sym("h"), int64_t{0}), sexp(al_sym("break"))),
          sexp(
            al_sym("sys-void"),
            al_sym("futex"),
            sexp(al_sym("sym-addr"), "rt_pool_l1_helpers"),
            int64_t{128},
            al_sym("h"),
            int64_t{0},
            int64_t{0},
            int64_t{0}
          )
        )
      ),
      sexp(al_sym("call-void"), "rt_w2p_pool_exit_steal", al_sym("save_buf")),
      sexp(
        al_sym("memcpy"),
        sexp(al_sym("i64->ptr"), al_sym("local_out")),
        sexp(al_sym("i64->ptr"), al_sym("out_a")),
        sexp(al_sym("shl"), al_sym("n"), int64_t{3})
      ),
      sexp(al_sym("call-void"), "rt_w2p_tc_lock_clr", int64_t{8}),
      sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("l1lk")),
      sexp(
        al_sym("call-void"),
        "rt_w2p_pool_check_traps",
        al_sym("local_out"),
        al_sym("n"),
        int64_t{0},
        int64_t{0},
        int64_t{0}
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("tc0"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("base")))),
        sexp(
          al_sym("$x45"),
          sexp(al_sym("+"), al_sym("tc0"), int64_t{69656}),
          int64_t{0},
          int64_t{0}
        ),
        sexp(
          al_sym("$x45"),
          sexp(al_sym("+"), al_sym("tc0"), int64_t{69664}),
          int64_t{0},
          int64_t{0}
        ),
        sexp(
          al_sym("$x45"),
          sexp(al_sym("+"), al_sym("tc0"), int64_t{69672}),
          int64_t{0},
          al_sym("local_out")
        ),
        sexp(
          al_sym("$x45"),
          sexp(al_sym("+"), al_sym("tc0"), int64_t{69680}),
          int64_t{0},
          al_sym("n")
        ),
        sexp(
          al_sym("$x45"),
          sexp(al_sym("+"), al_sym("tc0"), int64_t{69688}),
          int64_t{0},
          int64_t{0}
        )
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(
            al_sym("out"),
            al_sym("val"),
            sexp(al_sym("call"), "rt_w2p_alloc_vec_nil", al_sym("n"))
          ),
          sexp(al_sym("m"), al_sym("i64"), int64_t{0})
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym("<"), al_sym("m"), al_sym("n")),
          sexp(
            al_sym("let"),
            sexp(sexp(al_sym("dv"), al_sym("val"), sexp(al_sym("call"), "rt_w2p_pool_dec_out", sexp(al_sym("loadx"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("local_out")), al_sym("m"), int64_t{8}, int64_t{0}), int64_t{0}))),
            sexp(al_sym("storex"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("local_out")), al_sym("m"), int64_t{8}, int64_t{0}, int64_t{0}),
            sexp(al_sym("$x45"), sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{69688}), int64_t{0}, sexp(al_sym("+"), al_sym("m"), int64_t{1})),
            sexp(al_sym("call-void"), "rt_rem_slot", sexp(al_sym("+"), sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{5}), sexp(al_sym("+"), int64_t{16}, sexp(al_sym("*"), al_sym("m"), int64_t{8}))), sexp(al_sym("val->i64"), al_sym("dv")))
          ),
          sexp(al_sym("set!"), al_sym("m"), sexp(al_sym("+"), al_sym("m"), int64_t{1}))
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("tc1"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("base")))),
          sexp(
            al_sym("$x45"),
            sexp(al_sym("+"), al_sym("tc1"), int64_t{69672}),
            int64_t{0},
            int64_t{0}
          ),
          sexp(
            al_sym("$x45"),
            sexp(al_sym("+"), al_sym("tc1"), int64_t{69680}),
            int64_t{0},
            int64_t{0}
          ),
          sexp(
            al_sym("$x45"),
            sexp(al_sym("+"), al_sym("tc1"), int64_t{69688}),
            int64_t{0},
            int64_t{0}
          )
        ),
        sexp(al_sym("ret"), al_sym("out"))
      )
    )
  )))))), sexp(
    al_sym("let"),
    sexp(
      sexp(
        al_sym("out"),
        al_sym("val"),
        sexp(al_sym("call"), "rt_w2p_alloc_vec_nil", al_sym("n"))
      ),
      sexp(al_sym("k"), al_sym("i64"), int64_t{0})
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("<"), al_sym("k"), al_sym("n")),
      sexp(al_sym("call-void"), "rt_w1s_sb_tick"),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("th"),
            al_sym("val"),
            sexp(
              al_sym("loadx"),
              al_sym("val"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("thunks")), int64_t{5})
              ),
              al_sym("k"),
              int64_t{8},
              int64_t{16}
            )
          ),
          sexp(
            al_sym("rv"),
            al_sym("val"),
            sexp(al_sym("call"), "rt_call_clo_task", al_sym("th"), int64_t{0}, int64_t{0})
          )
        ),
        sexp(
          al_sym("call-void"),
          "rt_rem_slot",
          sexp(
            al_sym("+"),
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("out")), int64_t{5}),
            sexp(al_sym("+"), int64_t{16}, sexp(al_sym("*"), al_sym("k"), int64_t{8}))
          ),
          sexp(al_sym("val->i64"), al_sym("rv"))
        )
      ),
      sexp(al_sym("set!"), al_sym("k"), sexp(al_sym("+"), al_sym("k"), int64_t{1}))
    ),
    sexp(al_sym("ret"), al_sym("out"))
  )))))));
}

/// Compact Wave 2 parallel work-stealing pool routines (part 19).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_19() {
  return sexp(sexp(al_sym("routine"), "rt_b_future", sexp(sexp(al_sym("thunk"), al_sym("val"))), al_sym("->"), sexp(al_sym("val")), sexp(
    al_sym("if"),
    sexp(
      al_sym("!="),
      sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("thunk")), int64_t{7}),
      int64_t{4}
    ),
    sexp(
      al_sym("progn"),
      sexp(al_sym("call-void"), "rt_err_notfn"),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(al_sym("impl"), sexp(
    al_sym("wasm32"),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("fp"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", int64_t{24}))),
      sexp(al_sym("$x45"), al_sym("fp"), int64_t{0}, int64_t{6320}),
      sexp(al_sym("$x45"), al_sym("fp"), int64_t{16}, int64_t{1}),
      sexp(
        al_sym("call-void"),
        "rt_rem_slot",
        sexp(al_sym("+"), al_sym("fp"), int64_t{8}),
        sexp(al_sym("val->i64"), al_sym("thunk"))
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("fp"), int64_t{5}))
      )
    )
  ), sexp(al_sym("portable"), sexp(
    al_sym("call-void"),
    "rt_ext_bytes_prescan_no_host",
    sexp(al_sym("val->i64"), al_sym("thunk"))
  ), sexp(
    al_sym("if"),
    sexp(
      al_sym("or"),
      sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
      sexp(al_sym("!="), sexp(al_sym("call"), "rt_w2p_in_jit_call_p"), int64_t{0})
    ),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("fp"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", int64_t{24}))),
      sexp(al_sym("$x45"), al_sym("fp"), int64_t{0}, int64_t{6320}),
      sexp(al_sym("$x45"), al_sym("fp"), int64_t{16}, int64_t{1}),
      sexp(
        al_sym("call-void"),
        "rt_rem_slot",
        sexp(al_sym("+"), al_sym("fp"), int64_t{8}),
        sexp(al_sym("val->i64"), al_sym("thunk"))
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("fp"), int64_t{5}))
      )
    )
  ), sexp(al_sym("call-void"), "rt_w2p_enter_multicore"), sexp(al_sym("call-void"), "rt_pool_ensure_init"), sexp(
    al_sym("$x13"),
    sexp(
      al_sym("load-acq"),
      al_sym("i64"),
      sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_nworkers")),
      int64_t{0}
    ),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("fp"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", int64_t{24}))),
      sexp(al_sym("$x45"), al_sym("fp"), int64_t{0}, int64_t{6320}),
      sexp(al_sym("$x45"), al_sym("fp"), int64_t{16}, int64_t{1}),
      sexp(
        al_sym("call-void"),
        "rt_rem_slot",
        sexp(al_sym("+"), al_sym("fp"), int64_t{8}),
        sexp(al_sym("val->i64"), al_sym("thunk"))
      ),
      sexp(
        al_sym("ret"),
        sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("fp"), int64_t{5}))
      )
    )
  ), sexp(al_sym("call-void"), "rt_w2p_fut_gc_pressure"), sexp(al_sym("let*"), sexp(
    sexp(al_sym("fp0"), al_sym("i64"), sexp(al_sym("call"), "rt_alloc", int64_t{24})),
    sexp(
      al_sym("fval"),
      al_sym("val"),
      sexp(al_sym("i64->val"), sexp(al_sym("or"), al_sym("fp0"), int64_t{5}))
    )
  ), sexp(al_sym("$x45"), al_sym("fp0"), int64_t{0}, int64_t{6320}), sexp(al_sym("$x50"), al_sym("fp0"), int64_t{8}, sexp(nullptr)), sexp(al_sym("$x45"), al_sym("fp0"), int64_t{16}, int64_t{1}), sexp(
    al_sym("let*"),
    sexp(
      sexp(
        al_sym("cp"),
        al_sym("ptr"),
        sexp(
          al_sym("i64->ptr"),
          sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("thunk")), int64_t{4})
        )
      ),
      sexp(
        al_sym("$x2"),
        al_sym("fn_p"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{8}),
        al_sym("ar"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{16}),
        al_sym("nenv"),
        sexp(al_sym("load"), al_sym("i64"), al_sym("cp"), int64_t{24})
      ),
      sexp(
        al_sym("sv"),
        al_sym("val"),
        sexp(al_sym("load"), al_sym("val"), al_sym("cp"), int64_t{32})
      ),
      sexp(al_sym("env_msg"), al_sym("i64"), int64_t{0})
    ),
    sexp(
      al_sym("if"),
      sexp(
        al_sym("or"),
        sexp(al_sym(">"), al_sym("nenv"), int64_t{0}),
        sexp(al_sym("!="), sexp(al_sym("val->i64"), al_sym("sv")), int64_t{7})
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("acc"), al_sym("val"), sexp(nullptr)),
          sexp(al_sym("i"), al_sym("i64"), sexp(al_sym("-"), al_sym("nenv"), int64_t{1}))
        ),
        sexp(
          al_sym("while"),
          sexp(al_sym(">="), al_sym("i"), int64_t{0}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("ev"),
                al_sym("val"),
                sexp(
                  al_sym("loadx"),
                  al_sym("val"),
                  sexp(
                    al_sym("i64->ptr"),
                    sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("thunk")), int64_t{4})
                  ),
                  al_sym("i"),
                  int64_t{8},
                  int64_t{40}
                )
              )
            ),
            sexp(
              al_sym("set!"),
              al_sym("acc"),
              sexp(al_sym("call"), "rt_b_cons", al_sym("ev"), al_sym("acc"))
            )
          ),
          sexp(al_sym("set!"), al_sym("i"), sexp(al_sym("-"), al_sym("i"), int64_t{1}))
        ),
        sexp(
          al_sym("set!"),
          al_sym("acc"),
          sexp(al_sym("call"), "rt_b_cons", al_sym("sv"), al_sym("acc"))
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("em"), al_sym("i64")), sexp(al_sym("es"), al_sym("i64"))),
          sexp(al_sym("call"), "rt_w2p_xfer_pack", al_sym("acc")),
          sexp(
            al_sym("$x13"),
            al_sym("em"),
            sexp(al_sym("call-void"), "rt_w2p_xfer_raise", al_sym("es"))
          ),
          sexp(al_sym("set!"), al_sym("env_msg"), al_sym("em"))
        )
      )
    ),
    sexp(
      al_sym("$x9"),
      sexp(al_sym("blk"), sexp(al_sym("call"), "rt_w2p_msg_alloc", int64_t{0})),
      sexp(
        al_sym("$x13"),
        al_sym("blk"),
        sexp(
          al_sym("progn"),
          sexp(
            al_sym("$x12"),
            al_sym("env_msg"),
            sexp(al_sym("call-void"), "rt_w2p_msg_free", al_sym("env_msg"))
          ),
          sexp(al_sym("call-void"), "rt_gc_oom"),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      ),
      sexp(
        al_sym("let"),
        sexp(sexp(al_sym("bp"), al_sym("ptr"), sexp(al_sym("i64->ptr"), al_sym("blk")))),
        sexp(
          al_sym("$x3"),
          al_sym("bp"),
          int64_t{0},
          int64_t{0},
          int64_t{8},
          al_sym("fn_p"),
          int64_t{16},
          al_sym("ar"),
          int64_t{24},
          al_sym("nenv"),
          int64_t{32},
          al_sym("env_msg"),
          int64_t{40},
          int64_t{0},
          int64_t{48},
          sexp(al_sym("tc-load"), al_sym("base")),
          int64_t{56},
          int64_t{2},
          int64_t{64},
          int64_t{0},
          int64_t{72},
          int64_t{0}
        )
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("wreg"),
          sexp(
            al_sym("call"),
            "rt_w1s_fut_weak_reg",
            sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("fval")), int64_t{5}),
            al_sym("blk"),
            int64_t{0}
          ),
          al_sym("flk"),
          sexp(al_sym("sym-addr"), "rt_pool_fut_lock"),
          al_sym("pushed"),
          int64_t{0}
        ),
        sexp(
          al_sym("$x12"),
          al_sym("wreg"),
          sexp(
            al_sym("progn"),
            sexp(al_sym("call-void"), "rt_spin_lock", al_sym("flk")),
            sexp(al_sym("call-void"), "rt_w2p_tc_lock_set", int64_t{32}),
            sexp(
              al_sym("$x9"),
              sexp(
                al_sym("ring"),
                sexp(
                  al_sym("load"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_fut_ring")),
                  int64_t{0}
                )
              ),
              sexp(
                al_sym("$x11"),
                sexp(al_sym("=="), al_sym("ring"), int64_t{0}),
                sexp(
                  al_sym("set!"),
                  al_sym("ring"),
                  sexp(al_sym("call"), "rt_perm_alloc_try", int64_t{2048})
                ),
                sexp(
                  al_sym("if"),
                  sexp(al_sym("!="), al_sym("ring"), int64_t{0}),
                  sexp(
                    al_sym("$x48"),
                    sexp(al_sym("sym-addr"), "rt_pool_fut_ring"),
                    int64_t{0},
                    al_sym("ring")
                  )
                )
              ),
              sexp(
                al_sym("$x12"),
                al_sym("ring"),
                sexp(
                  al_sym("$x8"),
                  sexp(
                    al_sym("hd"),
                    sexp(al_sym("$x6"), sexp(al_sym("sym-addr"), "rt_pool_fut_head"), int64_t{0}),
                    al_sym("tl"),
                    sexp(al_sym("$x6"), sexp(al_sym("sym-addr"), "rt_pool_fut_tail"), int64_t{0})
                  ),
                  sexp(
                    al_sym("$x11"),
                    sexp(al_sym("<"), sexp(al_sym("-"), al_sym("tl"), al_sym("hd")), int64_t{256}),
                    sexp(
                      al_sym("storex"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), al_sym("ring")),
                      sexp(al_sym("and"), al_sym("tl"), int64_t{255}),
                      int64_t{8},
                      int64_t{0},
                      al_sym("blk")
                    ),
                    sexp(
                      al_sym("$x48"),
                      sexp(al_sym("sym-addr"), "rt_pool_fut_tail"),
                      int64_t{0},
                      sexp(al_sym("+"), al_sym("tl"), int64_t{1})
                    ),
                    sexp(al_sym("set!"), al_sym("pushed"), int64_t{1})
                  )
                )
              )
            ),
            sexp(al_sym("call-void"), "rt_w2p_tc_lock_clr", int64_t{32}),
            sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("flk"))
          )
        ),
        sexp(
          al_sym("$x12"),
          al_sym("pushed"),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("$x48"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("fval")), int64_t{5}),
              int64_t{16},
              al_sym("blk")
            ),
            sexp(
              al_sym("xadd"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("sym-addr"), "rt_pool_wake_seq")),
              int64_t{0},
              int64_t{1}
            ),
            sexp(
              al_sym("sys-void"),
              al_sym("futex"),
              sexp(al_sym("sym-addr"), "rt_pool_wake_seq"),
              int64_t{129},
              int64_t{1},
              int64_t{0},
              int64_t{0},
              int64_t{0}
            ),
            sexp(al_sym("ret"), al_sym("fval"))
          ),
          sexp(
            al_sym("progn"),
            sexp(
              al_sym("if"),
              sexp(al_sym("!="), al_sym("wreg"), int64_t{0}),
              sexp(al_sym("call-void"), "rt_w1s_fut_weak_unreg", al_sym("blk"))
            ),
            sexp(
              al_sym("$x3"),
              sexp(al_sym("i64->ptr"), al_sym("blk")),
              int64_t{8},
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), sexp(al_sym("arch-id")), int64_t{1}),
                int64_t{16384},
                int64_t{4096}
              ),
              int64_t{16},
              int64_t{0}
            ),
            sexp(al_sym("call-void"), "rt_w2p_msg_free", al_sym("blk")),
            sexp(
              al_sym("$x12"),
              al_sym("env_msg"),
              sexp(al_sym("call-void"), "rt_w2p_msg_free", al_sym("env_msg"))
            ),
            sexp(
              al_sym("let"),
              sexp(
                sexp(
                  al_sym("fp"),
                  al_sym("i64"),
                  sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("fval")), int64_t{5})
                )
              ),
              sexp(
                al_sym("call-void"),
                "rt_rem_slot",
                sexp(al_sym("+"), al_sym("fp"), int64_t{8}),
                sexp(al_sym("val->i64"), al_sym("thunk"))
              ),
              sexp(al_sym("$x48"), al_sym("fp"), int64_t{16}, int64_t{1}),
              sexp(al_sym("ret"), al_sym("fval"))
            )
          )
        )
      )
    )
  ))))), sexp(
    al_sym("routine"),
    "rt_b_futurep",
    sexp(sexp(al_sym("x"), al_sym("val"))),
    al_sym("val"),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("x")))),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
        sexp(al_sym("ret"), sexp(nullptr))
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("=="),
          sexp(
            al_sym("and"),
            sexp(
              al_sym("load"),
              al_sym("i64"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
              int64_t{0}
            ),
            int64_t{248}
          ),
          int64_t{176}
        ),
        sexp(al_sym("ret"), sexp(al_sym("true")))
      ),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(
    al_sym("routine"),
    "rt_w2p_fut_gc_pressure",
    nullptr,
    al_sym("->"),
    nullptr,
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("tab"),
        sexp(
          al_sym("$x6"),
          sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{69720}),
          int64_t{0}
        ),
        al_sym("sb"),
        sexp(al_sym("tc-load"), al_sym("sandbox"))
      ),
      sexp(al_sym("if"), sexp(al_sym("=="), al_sym("tab"), int64_t{0}), sexp(al_sym("ret"))),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("flen"),
          sexp(al_sym("load"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("tab")), int64_t{8}),
          al_sym("fhd"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("tab")),
            int64_t{24}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("and"),
            sexp(al_sym("!="), al_sym("sb"), int64_t{1}),
            sexp(al_sym("!="), al_sym("sb"), int64_t{2}),
            sexp(al_sym(">="), al_sym("flen"), int64_t{64}),
            sexp(
              al_sym(">="),
              al_sym("flen"),
              sexp(al_sym("shl"), sexp(al_sym("shr"), al_sym("fhd"), int64_t{32}), int64_t{1})
            )
          ),
          sexp(
            al_sym("progn"),
            sexp(al_sym("tc-store"), al_sym("is-major"), int64_t{1}),
            sexp(al_sym("call-void"), "rt_gc_entry")
          )
        )
      )
    ),
    sexp(
      al_sym("call-void"),
      "rt_w2p_fut_drain_dead",
      sexp(al_sym("tc-load"), al_sym("base"))
    )
  ), sexp(
    al_sym("routine"),
    "rt_w2p_hold_gc_pressure",
    nullptr,
    al_sym("->"),
    nullptr,
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("sb"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("sandbox")))),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym("!="), al_sym("sb"), int64_t{1}),
          sexp(al_sym("!="), al_sym("sb"), int64_t{2})
        ),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("stats"),
              al_sym("ptr"),
              sexp(
                al_sym("i64->ptr"),
                sexp(al_sym("+"), sexp(al_sym("tc-load"), al_sym("base")), int64_t{69704})
              )
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("or"),
              sexp(
                al_sym("u>="),
                sexp(al_sym("load"), al_sym("i64"), al_sym("stats"), int64_t{0}),
                int64_t{134217728}
              ),
              sexp(
                al_sym("u>="),
                sexp(al_sym("load"), al_sym("i64"), al_sym("stats"), int64_t{8}),
                int64_t{256}
              )
            ),
            sexp(
              al_sym("progn"),
              sexp(al_sym("tc-store"), al_sym("is-major"), int64_t{1}),
              sexp(al_sym("call-void"), "rt_gc_entry")
            )
          )
        )
      )
    ),
    sexp(al_sym("tailcall"), "rt_w2p_fut_gc_pressure")
  ), sexp(
    al_sym("routine"),
    "rt_w2p_fut_can_cache",
    sexp(sexp(al_sym("$x7"), al_sym("fobj"), al_sym("blk"))),
    al_sym("i64"),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("tc"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("base")))),
      sexp(
        al_sym("if"),
        sexp(al_sym("!="), sexp(al_sym("tc-load"), al_sym("arena-depth")), int64_t{0}),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("$x12"),
        sexp(al_sym("$x6"), sexp(al_sym("+"), al_sym("tc"), int64_t{69632}), int64_t{0}),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("and"),
          sexp(al_sym("!="), al_sym("blk"), int64_t{0}),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), al_sym("blk")),
                int64_t{48}
              ),
              al_sym("tc")
            ),
            sexp(
              al_sym("!="),
              sexp(
                al_sym("load-acq"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("blk"), int64_t{64})),
                int64_t{0}
              ),
              int64_t{0}
            )
          )
        ),
        sexp(al_sym("ret"), int64_t{0})
      ),
      sexp(
        al_sym("let"),
        sexp(
          sexp(al_sym("ns"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("nursery-start"))),
          sexp(al_sym("ne"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("nursery-end"))),
          sexp(al_sym("os"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("old-start"))),
          sexp(al_sym("oe"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("old-end")))
        ),
        sexp(
          al_sym("if"),
          sexp(
            al_sym("or"),
            sexp(
              al_sym("and"),
              sexp(al_sym("!="), al_sym("ns"), int64_t{0}),
              sexp(al_sym("u>="), al_sym("fobj"), al_sym("ns")),
              sexp(al_sym("u<"), al_sym("fobj"), al_sym("ne"))
            ),
            sexp(
              al_sym("and"),
              sexp(al_sym("!="), al_sym("os"), int64_t{0}),
              sexp(al_sym("u>="), al_sym("fobj"), al_sym("os")),
              sexp(al_sym("u<"), al_sym("fobj"), al_sym("oe"))
            )
          ),
          sexp(al_sym("ret"), int64_t{1})
        )
      ),
      sexp(al_sym("ret"), int64_t{0})
    )
  ));
}

/// Compact Wave 2 parallel work-stealing pool routines (part 20).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_20() {
  return sexp(sexp(
    al_sym("routine"),
    "rt_w2p_fut_cache_and_free",
    sexp(
      sexp(al_sym("fut"), al_sym("val")),
      sexp(al_sym("res"), al_sym("val")),
      sexp(al_sym("$x7"), al_sym("blk"), al_sym("is_err"))
    ),
    al_sym("->"),
    sexp(al_sym("val")),
    sexp(
      al_sym("let"),
      sexp(
        sexp(
          al_sym("fobj0"),
          al_sym("i64"),
          sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("fut")), int64_t{5})
        )
      ),
      sexp(
        al_sym("$x13"),
        sexp(al_sym("call"), "rt_w2p_fut_can_cache", al_sym("fobj0"), al_sym("blk")),
        sexp(al_sym("ret"), al_sym("res"))
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("flk"),
          sexp(al_sym("sym-addr"), "rt_pool_fut_lock"),
          al_sym("freed"),
          int64_t{0}
        ),
        sexp(al_sym("call-void"), "rt_spin_lock", al_sym("flk")),
        sexp(al_sym("call-void"), "rt_w2p_tc_lock_set", int64_t{32}),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("fobj"),
              al_sym("i64"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("fut")), int64_t{5})
            )
          ),
          sexp(
            al_sym("if"),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("=="),
                sexp(
                  al_sym("load-acq"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("fobj")),
                  int64_t{16}
                ),
                al_sym("blk")
              ),
              sexp(
                al_sym("=="),
                sexp(
                  al_sym("load-acq"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("blk"), int64_t{64})),
                  int64_t{0}
                ),
                int64_t{0}
              )
            ),
            sexp(
              al_sym("progn"),
              sexp(
                al_sym("call-void"),
                "rt_rem_slot",
                sexp(al_sym("+"), al_sym("fobj"), int64_t{8}),
                sexp(al_sym("val->i64"), al_sym("res"))
              ),
              sexp(
                al_sym("$x48"),
                al_sym("fobj"),
                int64_t{16},
                sexp(
                  al_sym("if"),
                  sexp(al_sym("=="), al_sym("is_err"), int64_t{0}),
                  int64_t{0},
                  int64_t{2}
                )
              ),
              sexp(al_sym("set!"), al_sym("freed"), int64_t{1})
            )
          )
        ),
        sexp(al_sym("call-void"), "rt_w2p_tc_lock_clr", int64_t{32}),
        sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("flk")),
        sexp(
          al_sym("$x11"),
          sexp(al_sym("!="), al_sym("freed"), int64_t{0}),
          sexp(al_sym("call-void"), "rt_w1s_fut_weak_unreg", al_sym("blk")),
          sexp(al_sym("call-void"), "rt_w2p_fut_release_blk", al_sym("blk"))
        ),
        sexp(al_sym("ret"), al_sym("res"))
      )
    )
  ), sexp(al_sym("routine"), "rt_b_force", sexp(sexp(al_sym("fut"), al_sym("val"))), al_sym("->"), sexp(al_sym("val")), sexp(al_sym("impl"), sexp(
    al_sym("wasm32"),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("fut")))),
      sexp(
        al_sym("$x11"),
        sexp(
          al_sym("or"),
          sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
          sexp(
            al_sym("!="),
            sexp(
              al_sym("and"),
              sexp(
                al_sym("load"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
                int64_t{0}
              ),
              int64_t{248}
            ),
            int64_t{176}
          )
        ),
        sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_not_fut")),
        sexp(al_sym("ret"), sexp(nullptr))
      ),
      sexp(
        al_sym("$x9"),
        sexp(
          al_sym("st"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
            int64_t{16}
          )
        ),
        sexp(
          al_sym("if"),
          sexp(al_sym("=="), al_sym("st"), int64_t{0}),
          sexp(
            al_sym("ret"),
            sexp(
              al_sym("load"),
              al_sym("val"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
              int64_t{8}
            )
          )
        ),
        sexp(
          al_sym("$x11"),
          sexp(al_sym("=="), al_sym("st"), int64_t{2}),
          sexp(
            al_sym("call-void"),
            "rt_fatal_str",
            sexp(
              al_sym("load"),
              al_sym("val"),
              sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
              int64_t{8}
            )
          ),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("let*"),
          sexp(
            sexp(
              al_sym("th"),
              al_sym("val"),
              sexp(
                al_sym("load"),
                al_sym("val"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
                int64_t{8}
              )
            ),
            sexp(
              al_sym("rv"),
              al_sym("val"),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("arena-depth")), int64_t{0}),
                sexp(al_sym("call-clo"), al_sym("th")),
                sexp(al_sym("call"), "rt_w2p_wasm_call0", al_sym("th"))
              )
            )
          ),
          sexp(
            al_sym("$x9"),
            sexp(
              al_sym("fobj"),
              sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("fut")), int64_t{5}),
              al_sym("ns"),
              sexp(al_sym("tc-load"), al_sym("nursery-start")),
              al_sym("ne"),
              sexp(al_sym("tc-load"), al_sym("nursery-end")),
              al_sym("os"),
              sexp(al_sym("tc-load"), al_sym("old-start")),
              al_sym("oe"),
              sexp(al_sym("tc-load"), al_sym("old-end"))
            ),
            sexp(
              al_sym("$x11"),
              sexp(
                al_sym("or"),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("!="), al_sym("ns"), int64_t{0}),
                  sexp(al_sym("u>="), al_sym("fobj"), al_sym("ns")),
                  sexp(al_sym("u<"), al_sym("fobj"), al_sym("ne"))
                ),
                sexp(
                  al_sym("and"),
                  sexp(al_sym("!="), al_sym("os"), int64_t{0}),
                  sexp(al_sym("u>="), al_sym("fobj"), al_sym("os")),
                  sexp(al_sym("u<"), al_sym("fobj"), al_sym("oe"))
                )
              ),
              sexp(
                al_sym("call-void"),
                "rt_rem_slot",
                sexp(al_sym("+"), al_sym("fobj"), int64_t{8}),
                sexp(al_sym("val->i64"), al_sym("rv"))
              ),
              sexp(al_sym("$x45"), al_sym("fobj"), int64_t{16}, int64_t{0})
            )
          ),
          sexp(al_sym("ret"), al_sym("rv"))
        )
      )
    )
  ), sexp(al_sym("portable"), sexp(
    al_sym("call-void"),
    "rt_w2p_fut_drain_dead",
    sexp(al_sym("tc-load"), al_sym("base"))
  ), sexp(al_sym("let"), sexp(sexp(al_sym("w"), al_sym("i64"), sexp(al_sym("val->i64"), al_sym("fut")))), sexp(
    al_sym("$x11"),
    sexp(
      al_sym("or"),
      sexp(al_sym("!="), sexp(al_sym("and"), al_sym("w"), int64_t{7}), int64_t{5}),
      sexp(
        al_sym("!="),
        sexp(
          al_sym("and"),
          sexp(
            al_sym("load"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
            int64_t{0}
          ),
          int64_t{248}
        ),
        int64_t{176}
      )
    ),
    sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_not_fut")),
    sexp(al_sym("ret"), sexp(nullptr))
  ), sexp(al_sym("let"), sexp(
    sexp(
      al_sym("st"),
      al_sym("i64"),
      sexp(
        al_sym("load-acq"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
        int64_t{16}
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("st"), int64_t{0}),
    sexp(
      al_sym("ret"),
      sexp(
        al_sym("load"),
        al_sym("val"),
        sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
        int64_t{8}
      )
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("st"), int64_t{2}),
    sexp(
      al_sym("let"),
      sexp(sexp(al_sym("av"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{8}))),
      sexp(
        al_sym("store"),
        al_sym("val"),
        al_sym("av"),
        int64_t{0},
        sexp(
          al_sym("load"),
          al_sym("val"),
          sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
          int64_t{8}
        )
      ),
      sexp(al_sym("call-void"), "rt_b_error", int64_t{1}, al_sym("av")),
      sexp(al_sym("ret"), sexp(nullptr))
    )
  ), sexp(
    al_sym("if"),
    sexp(al_sym("=="), al_sym("st"), int64_t{1}),
    sexp(
      al_sym("let*"),
      sexp(
        sexp(
          al_sym("th"),
          al_sym("val"),
          sexp(
            al_sym("load"),
            al_sym("val"),
            sexp(al_sym("i64->ptr"), sexp(al_sym("-"), al_sym("w"), int64_t{5})),
            int64_t{8}
          )
        ),
        sexp(
          al_sym("rv"),
          al_sym("val"),
          sexp(al_sym("call"), "rt_call_clo_task", al_sym("th"), int64_t{0}, int64_t{0})
        ),
        sexp(
          al_sym("fobj0"),
          al_sym("i64"),
          sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("fut")), int64_t{5})
        )
      ),
      sexp(
        al_sym("$x12"),
        sexp(al_sym("call"), "rt_w2p_fut_can_cache", al_sym("fobj0"), int64_t{0}),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("flk"), al_sym("i64"), sexp(al_sym("sym-addr"), "rt_pool_fut_lock"))),
          sexp(al_sym("call-void"), "rt_spin_lock", al_sym("flk")),
          sexp(al_sym("call-void"), "rt_w2p_tc_lock_set", int64_t{32}),
          sexp(
            al_sym("let"),
            sexp(
              sexp(
                al_sym("fobj"),
                al_sym("i64"),
                sexp(al_sym("-"), sexp(al_sym("val->i64"), al_sym("fut")), int64_t{5})
              )
            ),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("=="),
                sexp(
                  al_sym("load-acq"),
                  al_sym("i64"),
                  sexp(al_sym("i64->ptr"), al_sym("fobj")),
                  int64_t{16}
                ),
                int64_t{1}
              ),
              sexp(
                al_sym("progn"),
                sexp(
                  al_sym("call-void"),
                  "rt_rem_slot",
                  sexp(al_sym("+"), al_sym("fobj"), int64_t{8}),
                  sexp(al_sym("val->i64"), al_sym("rv"))
                ),
                sexp(al_sym("$x48"), al_sym("fobj"), int64_t{16}, int64_t{0})
              )
            )
          ),
          sexp(al_sym("call-void"), "rt_w2p_tc_lock_clr", int64_t{32}),
          sexp(al_sym("call-void"), "rt_spin_unlock", al_sym("flk"))
        )
      ),
      sexp(al_sym("ret"), al_sym("rv"))
    )
  ), sexp(
    al_sym("$x8"),
    sexp(
      al_sym("blk"),
      al_sym("st"),
      al_sym("bst"),
      sexp(
        al_sym("load-acq"),
        al_sym("i64"),
        sexp(al_sym("i64->ptr"), al_sym("blk")),
        int64_t{0}
      )
    ),
    sexp(
      al_sym("$x13"),
      al_sym("bst"),
      sexp(
        al_sym("progn"),
        sexp(
          al_sym("$x11"),
          sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
          sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_sb_fut")),
          sexp(al_sym("ret"), sexp(nullptr))
        ),
        sexp(
          al_sym("let-mv"),
          sexp(sexp(al_sym("old"), al_sym("i64")), sexp(al_sym("ok"), al_sym("b1"))),
          sexp(
            al_sym("cas"),
            al_sym("i64"),
            sexp(al_sym("i64->ptr"), al_sym("blk")),
            int64_t{0},
            int64_t{0},
            int64_t{1}
          ),
          sexp(
            al_sym("if"),
            al_sym("ok"),
            sexp(
              al_sym("let"),
              sexp(
                sexp(al_sym("saved_sb"), al_sym("i64"), sexp(al_sym("tc-load"), al_sym("sandbox"))),
                sexp(al_sym("rv"), al_sym("val"), sexp(nullptr))
              ),
              sexp(
                al_sym("xadd"),
                al_sym("i64"),
                sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("blk"), int64_t{56})),
                int64_t{0},
                int64_t{1}
              ),
              sexp(
                al_sym("if"),
                sexp(al_sym("=="), al_sym("saved_sb"), int64_t{3}),
                sexp(
                  al_sym("$x8"),
                  sexp(
                    al_sym("tc"),
                    sexp(al_sym("tc-load"), al_sym("base")),
                    al_sym("prev_blk"),
                    sexp(
                      al_sym("load"),
                      al_sym("i64"),
                      sexp(al_sym("i64->ptr"), sexp(al_sym("+"), al_sym("tc"), int64_t{69696})),
                      int64_t{0}
                    )
                  ),
                  sexp(al_sym("$x45"), al_sym("blk"), int64_t{72}, al_sym("prev_blk")),
                  sexp(
                    al_sym("$x45"),
                    sexp(al_sym("+"), al_sym("tc"), int64_t{69696}),
                    int64_t{0},
                    al_sym("blk")
                  ),
                  sexp(
                    al_sym("set!"),
                    al_sym("rv"),
                    sexp(al_sym("call"), "rt_w2p_exec_future_inline_try", al_sym("blk"), al_sym("prev_blk"))
                  )
                ),
                sexp(
                  al_sym("progn"),
                  sexp(al_sym("tc-store"), al_sym("sandbox"), int64_t{0}),
                  sexp(
                    al_sym("set!"),
                    al_sym("rv"),
                    sexp(al_sym("call"), "rt_pool_exec_future", al_sym("blk"))
                  ),
                  sexp(al_sym("tc-store"), al_sym("sandbox"), al_sym("saved_sb"))
                )
              ),
              sexp(
                al_sym("if"),
                sexp(
                  al_sym("=="),
                  sexp(
                    al_sym("load-acq"),
                    al_sym("i64"),
                    sexp(al_sym("i64->ptr"), al_sym("blk")),
                    int64_t{0}
                  ),
                  int64_t{3}
                ),
                sexp(
                  al_sym("let*"),
                  sexp(
                    sexp(
                      al_sym("err_v"),
                      al_sym("val"),
                      sexp(al_sym("call"), "rt_w2p_pool_dec_out", sexp(al_sym("load-acq"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("blk")), int64_t{40}), int64_t{1})
                    ),
                    sexp(
                      al_sym("emsg"),
                      al_sym("val"),
                      sexp(al_sym("if"), sexp(al_sym("=="), sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("err_v")), int64_t{7}), int64_t{2}), al_sym("err_v"), sexp(al_sym("call"), "rt_b_format_sexp", al_sym("err_v")))
                    )
                  ),
                  sexp(
                    al_sym("call"),
                    "rt_w2p_fut_cache_and_free",
                    al_sym("fut"),
                    al_sym("emsg"),
                    al_sym("blk"),
                    int64_t{1}
                  ),
                  sexp(
                    al_sym("let"),
                    sexp(sexp(al_sym("av"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{8}))),
                    sexp(al_sym("store"), al_sym("val"), al_sym("av"), int64_t{0}, al_sym("emsg")),
                    sexp(al_sym("call-void"), "rt_b_error", int64_t{1}, al_sym("av")),
                    sexp(al_sym("ret"), sexp(nullptr))
                  )
                )
              ),
              sexp(
                al_sym("let"),
                sexp(
                  sexp(
                    al_sym("dv"),
                    al_sym("val"),
                    sexp(
                      al_sym("call"),
                      "rt_w2p_pool_dec_out",
                      sexp(al_sym("load-acq"), al_sym("i64"), sexp(al_sym("i64->ptr"), al_sym("blk")), int64_t{40}),
                      int64_t{1}
                    )
                  )
                ),
                sexp(
                  al_sym("tailcall"),
                  "rt_w2p_fut_cache_and_free",
                  al_sym("fut"),
                  al_sym("dv"),
                  al_sym("blk"),
                  int64_t{0}
                )
              )
            )
          )
        )
      )
    ),
    sexp(
      al_sym("while"),
      sexp(al_sym("=="), int64_t{1}, int64_t{1}),
      sexp(
        al_sym("set!"),
        al_sym("bst"),
        sexp(
          al_sym("load-acq"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("blk")),
          int64_t{0}
        )
      ),
      sexp(
        al_sym("if"),
        sexp(
          al_sym("or"),
          sexp(al_sym("=="), al_sym("bst"), int64_t{2}),
          sexp(al_sym("=="), al_sym("bst"), int64_t{3})
        ),
        sexp(al_sym("break"))
      ),
      sexp(
        al_sym("$x11"),
        sexp(al_sym("=="), sexp(al_sym("tc-load"), al_sym("sandbox")), int64_t{2}),
        sexp(al_sym("call-void"), "rt_fatal_str", sexp(al_sym("data"), "rt_d_w2p_msg_sb_fut")),
        sexp(al_sym("ret"), sexp(nullptr))
      ),
      sexp(
        al_sym("sys-void"),
        al_sym("futex"),
        al_sym("blk"),
        int64_t{128},
        al_sym("bst"),
        int64_t{0},
        int64_t{0},
        int64_t{0}
      )
    ),
    sexp(
      al_sym("$x9"),
      sexp(
        al_sym("enc"),
        sexp(
          al_sym("load-acq"),
          al_sym("i64"),
          sexp(al_sym("i64->ptr"), al_sym("blk")),
          int64_t{40}
        )
      ),
      sexp(
        al_sym("if"),
        sexp(al_sym("=="), al_sym("bst"), int64_t{2}),
        sexp(
          al_sym("let"),
          sexp(
            sexp(
              al_sym("dv"),
              al_sym("val"),
              sexp(al_sym("call"), "rt_w2p_pool_dec_out", al_sym("enc"), int64_t{1})
            )
          ),
          sexp(
            al_sym("tailcall"),
            "rt_w2p_fut_cache_and_free",
            al_sym("fut"),
            al_sym("dv"),
            al_sym("blk"),
            int64_t{0}
          )
        )
      ),
      sexp(
        al_sym("let*"),
        sexp(
          sexp(
            al_sym("err_msg"),
            al_sym("val"),
            sexp(al_sym("call"), "rt_w2p_pool_dec_out", al_sym("enc"), int64_t{1})
          ),
          sexp(
            al_sym("emsg"),
            al_sym("val"),
            sexp(
              al_sym("if"),
              sexp(
                al_sym("=="),
                sexp(al_sym("and"), sexp(al_sym("val->i64"), al_sym("err_msg")), int64_t{7}),
                int64_t{2}
              ),
              al_sym("err_msg"),
              sexp(al_sym("call"), "rt_b_format_sexp", al_sym("err_msg"))
            )
          )
        ),
        sexp(
          al_sym("call"),
          "rt_w2p_fut_cache_and_free",
          al_sym("fut"),
          al_sym("emsg"),
          al_sym("blk"),
          int64_t{1}
        ),
        sexp(
          al_sym("let"),
          sexp(sexp(al_sym("av"), al_sym("ptr"), sexp(al_sym("alloca"), int64_t{8}))),
          sexp(al_sym("store"), al_sym("val"), al_sym("av"), int64_t{0}, al_sym("emsg")),
          sexp(al_sym("call-void"), "rt_b_error", int64_t{1}, al_sym("av")),
          sexp(al_sym("ret"), sexp(nullptr))
        )
      )
    )
  )))))));
}

/// Compact Wave 2 parallel work-stealing pool routines (part 21).
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_g_21() {
  return xa_std_parse_lisp("(routine\"rt_w2p_wasm_arena_save\"((sbuf i64))-> nil(attrs noguard)(impl(wasm32($x11(== sbuf 0)(call-void\"rt_w2p_wasm_arena_unwind\"0)(ret))($x8(tc(tc-load base)d(tc-load arena-depth)cd(if(u> d 64)64 d))($x3(i64->ptr sbuf)0($x6(+ tc 70088)0)8 cd 16(tc-load arena-base)24(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt))32(tc-load arena-epoch))(memcpy(i64->ptr(+ sbuf 40))(i64->ptr(+ tc 63424))(shl cd 5))(if(> cd 1)(memcpy(i64->ptr(+ sbuf 2088))(i64->ptr(+ tc 72192))(shl cd 3)))($x45(+ tc 70088)0 sbuf)(tc-store arena-depth 0)(tc-store arena-base 0)(tc-store arena-epoch 0)(ret)))(portable(ret))))(routine\"rt_w2p_wasm_arena_restore\"((sbuf i64))-> nil(attrs noguard)(impl(wasm32($x8(tc(tc-load base)prev(load i64(i64->ptr sbuf)0)cd($x6 sbuf 8)abase($x6 sbuf 16)ep0($x6 sbuf 24)aep($x6 sbuf 32))($x45(+ tc 70088)0 prev)(memcpy(i64->ptr(+ tc 63424))(i64->ptr(+ sbuf 40))(shl cd 5))(if(> cd 1)(memcpy(i64->ptr(+ tc 72192))(i64->ptr(+ sbuf 2088))(shl cd 3)))(tc-store arena-depth cd)(tc-store arena-epoch aep)($x13 cd(progn(tc-store arena-base 0)(ret)))(if(!=(+(tc-load gc-minor-cnt)(tc-load gc-major-cnt))ep0)($x9(ns(tc-load nursery-start)i 0)(while(< i cd)($x45(+(+ tc 63424)(shl i 5))0 ns)(set! i(+ i 1)))(tc-store arena-base ns))(tc-store arena-base abase))($x9(top(+(+ tc 63424)(shl(- cd 1)5)))($x45 top 16(or($x6 top 16)1)))(ret)))(portable(ret))))(routine\"rt_w2p_wasm_arena_unwind\"((limit_ssp i64))-> nil(attrs noguard)(impl(wasm32($x8(tc(tc-load base)node($x6(+ tc 70088)0))(while(and(!= node 0)(u< node limit_ssp))(call-void\"rt_w2p_wasm_arena_restore\"node)(set! node($x6(+ tc 70088)0)))(ret)))(portable(ret))))(routine\"rt_w2p_wasm_call0\"((th val))->(val)(impl(wasm32($x9(sbuf(ptr->i64(alloca 2600)))(call-void\"rt_w2p_wasm_arena_save\"sbuf)(let((res val(call-clo th)))(call-void\"rt_w2p_wasm_arena_restore\"sbuf)(ret res))))(portable(ret(nil)))))(routine\"rt_w2p_wasm_call1\"((fn val)(a val))->(val)(impl(wasm32($x9(sbuf(ptr->i64(alloca 2600)))(call-void\"rt_w2p_wasm_arena_save\"sbuf)(let((res val(call-clo fn a)))(call-void\"rt_w2p_wasm_arena_restore\"sbuf)(ret res))))(portable(ret(nil)))))(routine\"rt_w2p_wasm_call2\"((fn val)(a val)(b val))->(val)(impl(wasm32($x9(sbuf(ptr->i64(alloca 2600)))(call-void\"rt_w2p_wasm_arena_save\"sbuf)(let((res val(call-clo fn a b)))(call-void\"rt_w2p_wasm_arena_restore\"sbuf)(ret res))))(portable(ret(nil)))))");
}

/// Raw compact work-stealing pool routine group for w2_par_pool.
// local
[[nodiscard]] AlVal xa_air_rt_w2p_pool_raw() {
  return al_append(xa_air_rt_w2p_pool_g_1(), al_append(xa_air_rt_w2p_pool_g_2(), al_append(xa_air_rt_w2p_pool_g_3(), al_append(xa_air_rt_w2p_pool_g_4(), al_append(xa_air_rt_w2p_pool_g_5(), al_append(xa_air_rt_w2p_pool_g_6(), al_append(xa_air_rt_w2p_pool_g_7(), al_append(xa_air_rt_w2p_pool_g_8(), al_append(xa_air_rt_w2p_pool_g_9(), al_append(xa_air_rt_w2p_pool_g_10(), al_append(xa_air_rt_w2p_pool_g_11(), al_append(xa_air_rt_w2p_pool_g_12(), al_append(xa_air_rt_w2p_pool_g_13(), al_append(xa_air_rt_w2p_pool_g_14(), al_append(xa_air_rt_w2p_pool_g_15(), al_append(xa_air_rt_w2p_pool_g_16(), al_append(xa_air_rt_w2p_pool_g_17(), al_append(xa_air_rt_w2p_pool_g_18(), al_append(xa_air_rt_w2p_pool_g_19(), al_append(xa_air_rt_w2p_pool_g_20(), xa_air_rt_w2p_pool_g_21()))))))))))))))))))));
}

/// Public export returning Wave 2 parallel work-stealing pool Alien-S v2 routines (eagerly expanded).
[[nodiscard]] AlVal xa_air_rt_w2p_pool_routines() {
  return xa_air_rt_w1n_expand_list(
    xa_air_rt_w2p_pool_raw(),
    nullptr,
    xa_air_rt_w1n_stmpl(),
    nullptr
  );
}

/// Lazy work-stealing pool routines expanded on demand only when reachable.
[[nodiscard]] AlVal xa_air_rt_w2p_pool_routines_lazy() {
  return xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_pool_raw(), al_sym("w2p"), nullptr, nullptr);
}


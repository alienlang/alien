# (\ /) Alien -- Agent Language: Immutable, Effect-safe, Native
# Day-to-day toolchain (compile, link, test, fmt, render, eval, native verifier, script runner): zero gcc, zero as/ld,
# zero libc, zero Python. Two stated exceptions: the one-time cold `make bootstrap` needs a C11 compiler + libm, and
# `make verify` needs lean (it fails closed without it; zero python3).

CC ?= cc
COMPILER ?= build/alien-compiler
# Host detection: Linux x86-64 is the default build; a macOS Apple Silicon host (Darwin + arm64) builds native arm64
# Mach-O executables instead (the `ifdef DARWIN_HOST` recipes below; docs/multi-target.md#native-macos-apple-silicon-host-build).
HOST_OS := $(shell uname -s 2>/dev/null || echo unknown)
HOST_ARCH := $(shell uname -m 2>/dev/null || echo unknown)
ifeq ($(HOST_OS)-$(HOST_ARCH),Darwin-arm64)
DARWIN_HOST := 1
# The cold bootstrap writes build/alien-bootstrap; later builds self-host from build/alien-compiler.
BOOTSTRAP_BIN ?= $(if $(wildcard build/alien-compiler),build/alien-compiler,build/alien-bootstrap)
# Keep rendered source views opt-in until native regeneration is verified on macOS.
NO_RENDER ?= 1
MACOS_MINOS ?= 14.0
DARWIN_CC ?= $(CC)
DARWIN_LDFLAGS ?= -lpthread -lm
DARWIN_COMPILER_OPT ?= -O2
DARWIN_TOOL_OPT ?= -O1
# 1 allows the one-compile proof of the compiler (see compiler-stages); it also needs BOOTSTRAP_OBJ.
DARWIN_ONE_COMPILE ?= 0
DARWIN_LINK = "$(DARWIN_CC)" -arch arm64 -mmacosx-version-min=$(MACOS_MINOS)
DARWIN_OBJ_CLI = --call xa-compile-air-obj-cli -- --target aarch64-apple-darwin --minos $(MACOS_MINOS)
# tools/cli/xa_compiler_main.aln gives the object-built compiler the `--call <fn>` dispatcher of the Linux ELF runtime.
COMPILER_MAIN := tools/cli/xa_compiler_main.aln
TIMEOUT_120 := $(shell for t in timeout gtimeout; do if command -v $$t >/dev/null 2>&1; then echo "$$t 120"; break; fi; done)
else
BOOTSTRAP_BIN ?= build/alien-compiler
TIMEOUT_120 := timeout 120
endif
# GNU make splits prerequisite lists on spaces even when the recipe quotes the path.
empty :=
space := $(empty) $(empty)
compiler-prereq = $(subst $(space),\$(space),$(COMPILER))
BUILD_CACHE_DIR ?= .build_cache
XAO_CACHE_DIR ?= $(HOME)/.cache/alien-xao
XAO_WORKERS ?= 4
NO_CACHE ?= 0
NO_RENDER ?= 0
RENDER_JOBS ?= 4
# Shared content-addressable cache for derived files: the generated x86-64 template table (`make templates`) and the
# rendered views written by tools/scripts/render-src.aln. It lives in the git common directory, so every worktree of one
# checkout shares a single copy and a fresh worktree, branch switch or rebase installs those files instead of
# regenerating them. $ALIEN_DERIVED_CACHE overrides the location; NO_CACHE=1, $ALIEN_NO_DERIVED_CACHE=1 and
# $ALIEN_SCRIPT_NO_CACHE=1 bypass it. `make assemble` is a plain concatenation (about 0.1 s) and is never cached.
GIT_COMMON_DIR := $(shell git rev-parse --git-common-dir 2>/dev/null || true)
ifneq ($(strip $(ALIEN_DERIVED_CACHE)),)
ifeq ($(origin DERIVED_CACHE_DIR),undefined)
DERIVED_CACHE_DIR := $(ALIEN_DERIVED_CACHE)
endif
else
ifneq ($(strip $(GIT_COMMON_DIR)),)
DERIVED_CACHE_DIR ?= $(GIT_COMMON_DIR)/alien-derived-cache
else
DERIVED_CACHE_DIR ?= $(BUILD_CACHE_DIR)/derived
endif
endif
export DERIVED_CACHE_DIR
# A script cache from the caller's environment would reach recipes that never validate it. SCRIPT_CACHE_SH exports its own.
unexport ALIEN_SCRIPT_CACHE
# abspath splits words, so prefix rather than normalize when the directory contains spaces.
override export ALIEN_DERIVED_CACHE := $(if $(findstring $(space),$(DERIVED_CACHE_DIR)),$(if $(filter /%,$(firstword $(DERIVED_CACHE_DIR))),,$(CURDIR)/)$(DERIVED_CACHE_DIR),$(abspath $(DERIVED_CACHE_DIR)))
ifneq ($(NO_CACHE),0)
override export ALIEN_NO_MACRO_CACHE := 1
endif
ifeq ($(ALIEN_SCRIPT_NO_CACHE),1)
override export ALIEN_NO_MACRO_CACHE := 1
endif
TMPL_SHARDS := $(addprefix src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl_,core.aln num.aln data.aln sys.aln sb.aln par.aln pal.aln)
TMPL_GEN_SRCS := tests/run_air_m4b_gen_templates.aln tests/air_m4b_gen_templates.aln \
	lib/str.aln lib/cli.aln lib/sh.aln lib/testkit.aln lib/ml/cabi_words.aln
COMPILER_MODULES := $(addprefix src/,ir/xa_ir_asm.aln ir/xa_ir_asm_enc.aln ir/xa_ir_asm_enc_p3.aln obj/xa_obj_elf.aln obj/xa_obj_macho.aln obj/xa_obj_coff.aln obj/xa_obj_wasm.aln stdlib/xa_stdlib.aln stdlib/xa_stdlib_embed.aln air/xa_air.aln air/xa_air_fmt.aln air/xa_air_verify.aln air/xa_air_verify_term.aln air/xa_air_verify_b.aln air/xa_air_lower.aln air/xa_air_lower_plan.aln air/xa_air_lower_expr.aln air/xa_air_lower_mod.aln air/xa_air_lower_dual.aln air/xa_air_lower_h2l.aln air/xa_air_lower_h2l_ops.aln air/xa_air_lower_h2l_flow.aln air/xa_air_lower_tvec.aln comp/xa_ffi_abi.aln air/rt/xa_air_rt.aln air/rt/xa_air_rt_expand.aln air/rt/xa_air_rt_core.aln air/rt/xa_air_rt_core_str.aln air/rt/xa_air_rt_link.aln air/rt/xa_air_rt_link_b.aln comp/fs/xa_fs_s3_ffi.aln comp/fs/xa_fs_s3_cabi.aln air/rt/xa_air_rt_pal.aln air/rt/xa_air_rt_pal_ffi.aln xa_air_rt_pal_lib.aln xa_air_rt_pal_win.aln xa_air_rt_w1_num.aln air/rt/xa_air_rt_w1_num_big.aln air/rt/xa_air_rt_w1_data.aln xa_air_rt_w1_data_hamt_a.aln air/rt/xa_air_rt_w1_data_hamt_b.aln air/rt/xa_air_rt_w1_data_str.aln xa_air_rt_w1_data_pvec.aln air/rt/xa_air_rt_w1_data_bytes.aln air/rt/xa_air_rt_w1_data_poly.aln air/rt/xa_air_rt_w1_data_aead.aln air/rt/xa_air_rt_w1_data_blake2b.aln air/rt/xa_air_rt_w1_data_sha1.aln air/rt/xa_air_rt_w1_data_hmac.aln air/rt/xa_air_rt_w1_data_modexp.aln air/rt/xa_air_rt_w1_data_siv.aln air/rt/xa_air_rt_w1_data_zc_crypto.aln xa_air_rt_w1_sys.aln air/rt/xa_air_rt_w1_sys_gc.aln air/rt/xa_air_rt_w1_sys_gc_b.aln air/rt/xa_air_rt_w1_sys_io.aln air/rt/xa_air_rt_w1_fd.aln air/rt/xa_air_rt_w1_r5.aln air/rt/xa_air_rt_w1_uring.aln air/rt/xa_air_rt_w1_otel.aln xa_air_rt_w2_sb.aln air/rt/xa_air_rt_w2_sb_iso.aln air/rt/xa_air_rt_w2_par.aln air/rt/xa_air_rt_w2_par_lock.aln air/rt/xa_air_rt_w2_par_pool.aln air/rt/xa_air_rt_w2_par_tcp.aln air/rt/x64_tmpl/xa_air_rt_x64_tmpl.aln air/rt/x64_tmpl/xa_air_rt_x64_tmpl_core.aln air/rt/x64_tmpl/xa_air_rt_x64_tmpl_num.aln air/rt/x64_tmpl/xa_air_rt_x64_tmpl_data.aln air/rt/x64_tmpl/xa_air_rt_x64_tmpl_sys.aln air/rt/x64_tmpl/xa_air_rt_x64_tmpl_sb.aln air/rt/x64_tmpl/xa_air_rt_x64_tmpl_par.aln air/rt/x64_tmpl/xa_air_rt_x64_tmpl_pal.aln air/opt/xa_air_opt_dense.aln air/opt/xa_air_opt.aln air/opt/xa_air_opt_b.aln air/opt/xa_air_opt_b_b.aln air/opt/xa_air_opt_airh.aln air/opt/xa_air_opt_sroa.aln air/opt/xa_air_opt_ipa.aln air/opt/xa_air_opt_ipa_ret.aln air/opt/xa_air_opt_airl_a.aln air/opt/xa_air_opt_airl_a_b.aln air/opt/xa_air_opt_airl_a2.aln air/opt/xa_air_opt_licm.aln air/opt/xa_air_opt_loop.aln air/opt/xa_air_opt_loop_inv.aln air/opt/xa_air_opt_simd_bce.aln air/opt/xa_air_opt_loop_vec.aln air/opt/xa_air_opt_loop_vec_u8.aln air/opt/xa_air_opt_loop_vec_f32.aln air/opt/xa_air_opt_loop_vec_f32_b.aln air/opt/xa_air_opt_loop_vec_f32_c.aln air/opt/xa_air_opt_loop_slp.aln xa_air_opt_vec_alias.aln air/opt/xa_air_opt_loop_bw.aln air/opt/xa_air_opt_vec_outer.aln air/opt/xa_air_opt_kb.aln air/opt/xa_air_opt_airl_c.aln air/opt/xa_air_opt_airl_b.aln air/opt/xa_air_opt_airl_b_b.aln air/opt/xa_air_opt_pwf.aln air/xa_air_pgo.aln air/xa_air_ra.aln air/xa_air_ra_live.aln air/xa_air_ra_alloc.aln air/xa_air_ra_emit.aln be/x64/xa_be_x64.aln be/x64/xa_be_x64_isel_a.aln be/x64/xa_be_x64_isel_a2.aln be/x64/xa_be_x64_isel_b.aln be/x64/xa_be_x64_isel_c.aln be/x64/xa_be_x64_term.aln be/x64/xa_be_x64_peep.aln be/x64/xa_be_x64_peep_b.aln be/x64/xa_be_x64_opts_a.aln be/x64/xa_be_x64_opts_a2.aln be/x64/xa_be_x64_opts_b.aln be/x64/xa_be_x64_api.aln be/x64/xa_be_x64_api_b.aln be/x64/xa_be_x64_tramp.aln be/x64/xa_be_x64_leaf.aln be/x64/xa_be_x64_priv.aln be/xa_be_leaf_iv.aln be/xa_be_leaf_rw.aln be/xa_be_leaf_rw2.aln be/xa_be_leaf_rw3.aln be/xa_be_leaf_unify.aln be/xa_be_leaf_splice.aln be/xa_be_leaf_frame.aln be/xa_be_leaf_mir.aln be/xa_be_leaf_a64.aln be/xa_be_leaf_unwind.aln be/xa_be_leaf_meta.aln be/x64/xa_be_x64_media_leaf.aln be/x64/xa_be_x64_r5_leaf.aln be/x64/xa_be_x64_p3.aln be/x64/xa_be_x64_fs_win64.aln be/a64/xa_be_a64.aln be/a64/xa_be_a64_asm_a.aln be/a64/xa_be_a64_asm_b.aln be/a64/xa_be_a64_elf.aln be/a64/xa_be_a64_abi.aln be/a64/xa_be_a64_isel_a.aln be/a64/xa_be_a64_isel_b.aln be/a64/xa_be_a64_term.aln be/a64/xa_be_a64_api_a.aln be/a64/xa_be_a64_api_b.aln be/a64/xa_be_a64_peep.aln be/a64/xa_be_a64_prog_a.aln be/a64/xa_be_a64_prog_b.aln be/a64/xa_be_a64_media_leaf.aln be/a64/xa_be_a64_r5_leaf.aln be/a64/xa_be_a64_r5_leaf_b.aln be/a64/xa_be_a64_tramp.aln be/a64/xa_be_a64_p3.aln be/wasm/xa_be_wasm.aln be/wasm/xa_be_wasm_isel.aln be/wasm/xa_be_wasm_isel_b.aln be/wasm/xa_be_wasm_vec.aln be/wasm/xa_be_wasm_vec_b.aln be/wasm/xa_be_wasm_vec_c.aln be/wasm/xa_be_wasm_diet.aln be/wasm/xa_be_wasm_cfg.aln be/wasm/xa_be_wasm_media_leaf.aln be/wasm/xa_be_wasm_r5_leaf.aln be/wasm/xa_be_wasm_p3.aln comp/macro/xa_comp_mac.aln comp/macro/xa_comp_mac_struct.aln comp/types/xa_comp_newtype.aln comp/macro/xa_comp_mac_match.aln comp/macro/xa_comp_mpat.aln comp/macro/xa_comp_mac_expand.aln comp/macro/xa_comp_mac_expand_b.aln comp/macro/xa_comp_mac_hygiene.aln comp/macro/xa_comp_mac_module.aln comp/traits/xa_comp_traits.aln comp/traits/xa_comp_traits_mono.aln comp/traits/xa_comp_traits_prepass.aln comp/traits/xa_comp_traits_mp.aln comp/traits/xa_comp_traits_at.aln comp/traits/xa_comp_traits_xu.aln comp/traits/xa_comp_tref.aln comp/traits/xa_comp_trdyn.aln comp/types/xa_comp_types.aln comp/types/xa_comp_types_unify.aln comp/types/xa_comp_types_join.aln comp/types/xa_comp_types_bipoly.aln comp/types/xa_comp_types_apply.aln comp/types/xa_comp_types_chk.aln comp/types/xa_comp_types_strict.aln comp/types/xa_comp_nt_erase.aln comp/xa_comp_o2.aln comp/xa_comp_o2_rewrite.aln comp/xa_comp_o2_fbip.aln air/opt/xa_air_opt_r2.aln air/opt/xa_air_opt_r3.aln air/opt/xa_air_opt_r3_b.aln air/opt/xa_air_opt_r4.aln air/opt/xa_air_opt_lsr.aln air/opt/xa_air_opt_lsr_b.aln air/opt/xa_air_opt_r5.aln air/opt/xa_air_opt_r6.aln air/opt/xa_air_opt_r7.aln air/opt/xa_air_opt_r8.aln comp/xa_comp_o2_noalloc.aln comp/types/xa_comp_caps.aln comp/types/xa_comp_caps_check.aln comp/types/xa_comp_borrow.aln comp/types/xa_comp_effclaim.aln comp/types/xa_comp_sym.aln comp/types/xa_comp_vecn.aln comp/types/xa_comp_vecn_lin.aln comp/types/xa_comp_vecn_unify.aln comp/xa_comp_cnt_bce.aln comp/types/xa_comp_refine.aln comp/types/xa_comp_refine_ctr.aln comp/types/xa_comp_rec.aln comp/types/xa_comp_rec_ty.aln comp/types/xa_comp_mty.aln xa_comp_mod.aln xa_comp_mod_b.aln xa_comp_mod_xao.aln comp/xa_comp_mod_xis.aln xa_comp_mod_iface.aln xa_comp_mod_macro.aln xa_comp_mod_mprelude.aln xa_comp_mod_mir.aln xa_comp_mod_tramp.aln xa_comp_mod_m4b.aln xa_comp_mod_m4b_b.aln xa_comp_mod_obj.aln comp/xa_comp_mod_lib_rt.aln comp/xa_comp_mod_freestanding.aln comp/xa_fs_s3_priv.aln comp/xa_fs_s3_static.aln comp/xa_fs_s3_atomics.aln obj/xa_obj_fs_static.aln obj/xa_obj_fs_coff.aln comp/xa_fs_s3_p3.aln comp/fs/xa_fs_s3_v128.aln comp/fs/xa_fs_s3_neon.aln comp/fs/xa_fs_s3_v256.aln comp/fs/xa_fs_s3_v512.aln comp/fs/xa_fs_s3_licm.aln comp/xa_opt_notes.aln air/opt/xa_air_opt_twin.aln comp/macro/xa_comp_modscope.aln comp/xa_comp_word.aln xa_comp_aead_x64.aln comp/xa_comp_aead_simd_x64.aln comp/xa_comp_modexp_x64.aln comp/xa_comp_aead_a64.aln dwarf/xa_dwarf_cfi.aln dwarf/xa_dwarf.aln dwarf/xa_dwarf_obj.aln dwarf/xa_dwarf_stmt.aln dwarf/xa_dwarf_a64.aln dwarf/xa_dwarf_loc.aln acr/xa_acr_driver.aln acr/xa_acr_x64_switch.aln acr/xa_acr_a64_switch.aln acr/xa_acr_links.aln acr/xa_acr_runtime.aln acr/xa_acr_runtime_core.aln acr/xa_acr_runtime_sched.aln acr/xa_acr_dirty_io.aln acr/xa_acr_dirty_io_pool.aln acr/xa_acr_reactor.aln acr/xa_acr_reactor_uring.aln acr/xa_acr_reactor_core.aln acr/xa_acr_reactor_net.aln acr/xa_acr_reactor_node.aln acr/xa_acr_reactor_tcp.aln acr/xa_acr_uring_pbuf.aln acr/xa_acr_par.aln acr/xa_acr_pass.aln acr/xa_acr_compile.aln acr/xa_acr_compile_a64.aln)
COMPILER_SELFTEST_MODULES := $(addprefix tests/compiler/selftest/xa_,air_selftest.aln air_opt_selftest_a.aln air_opt_selftest_b.aln air_opt_selftest_c.aln air_opt_selftest_d.aln air_ra_rt_selftest.aln be_x64_selftest_a.aln be_x64_selftest_b.aln be_a64_selftest_a.aln be_a64_selftest_b.aln be_wasm_selftest.aln be_misc_selftest.aln be_leaf_fixtures.aln be_leaf_tests.aln be_leaf_tests_b.aln be_leaf_tests_b2.aln be_leaf_tests_c.aln be_leaf_tests_d.aln acr_selftest.aln)
TMPL_NON_SHARD_MODULES := $(filter-out $(TMPL_SHARDS),$(COMPILER_MODULES))
# Pure-Alien surface-syntax (Alien-H) modules bundled into alien-render for `--lang alien-h`.
RENDER_SURFACE_MODULES := lib/json_scan.aln $(addprefix lib/surface/,sexpr.aln lex.aln smap.aln emit.aln parse_types.aln parse_loop.aln parse_expr.aln parse.aln print_helpers.aln print.aln alien_h.aln)

# alien-render source shards, in concatenation order: shared core, shared Python/JS/TS/Rust renderer,
# then Compact, Go, Erlang, C++, Swift, Kotlin, the self-tests and finally the tools/xa_render.aln CLI driver.
RENDER_MODULES := $(addprefix tools/render/xa_render_,core.aln core_traits.aln core_types.aln t12.aln t15.aln t18.aln t18b.aln t21.aln t21c.aln t21a.aln py_js_ts_rust_expr.aln py_js_ts_rust_forms.aln py_js_ts_rust_decls.aln compact.aln go.aln go_forms.aln erl.aln erl_forms.aln cpp.aln cpp_forms.aln cpp_prelude.aln swift.aln swift_forms.aln kotlin.aln kotlin_forms.aln selftest.aln selftest_regress.aln selftest_sk.aln selftest_types.aln selftest_t15.aln selftest_t18.aln selftest_t18b.aln selftest_t21.aln selftest_t21c.aln selftest_t21a.aln) tools/xa_render.aln
# alien-air-eval source shards, in concatenation order: values/arithmetic core, memory + parser + runtime helpers,
# runtime-call/SIMD evaluation, instruction dispatch and step loop, the self-test suite, then the tools/xa_air_eval.aln
# CLI driver.
# Linker forms are assembled in their original order, from the scope scanner through the CLI driver.
XAO_LINKER_MODULES := tools/common/xa_scope_scan.aln tools/link/xa_xao_scope.aln tools/link/xa_xao_t15.aln tools/link/xa_xao_xu.aln tools/link/xa_xao_t18.aln tools/link/xa_xao_t21.aln tools/link/xa_xao_t21a.aln tools/xao_linker/xa_xao_checked.aln tools/xao_linker/xa_xao_objects.aln tools/xao_linker/xa_xao_elf.aln tools/xao_linker/xa_xao_shake.aln tools/xao_linker/xa_xao_abi_entry.aln tools/xao_linker/xa_xao_interfaces.aln tools/xao_linker/xa_xao_interfaces_b.aln tools/xao_linker/xa_xao_build.aln tools/xao_linker/xa_xao_build_b.aln tools/xao_linker/xa_xao_self_test.aln tools/common/xa_diag_json_escape.aln tools/xao_linker/xa_xao_cli.aln tools/xa_xao_linker.aln
# alien-eval source shards, in concatenation order: scope scanner, reference evaluator, CLI driver,
# word builtins, then the later language features and their suites.
EVAL_MODULES := tools/common/xa_scope_scan.aln tools/eval/xa_eval_scope.aln tools/eval/xa_eval_core.aln tools/eval/xa_eval_control.aln tools/eval/xa_eval_types.aln tools/eval/xa_eval_traits.aln tools/eval/xa_eval_hot.aln tools/eval/xa_eval_builtins.aln tools/eval/xa_eval_modules.aln tools/eval/xa_eval_validate.aln tools/eval/xa_eval_match.aln tools/eval/xa_eval_dispatch.aln tests/tools/eval/xa_eval_tests_a.aln tests/tools/eval/xa_eval_tests_b.aln tools/xa_eval_ext.aln tools/eval/xa_eval_word.aln tools/eval/xa_eval_t12.aln tools/eval/xa_eval_t12s.aln tools/eval/xa_eval_t12e.aln tools/eval/xa_eval_caps.aln tools/eval/xa_eval_t15.aln tools/eval/xa_eval_t15_rec.aln tools/eval/xa_eval_t18.aln tools/eval/xa_eval_t18b.aln tools/eval/xa_eval_t21.aln tools/eval/xa_eval_t21a.aln tests/tools/eval/xa_eval_t11_tests.aln tests/tools/eval/xa_eval_t12_tests.aln tests/tools/eval/xa_eval_t15_tests.aln tests/tools/eval/xa_eval_t18_tests.aln tests/tools/eval/xa_eval_t18b_tests.aln tests/tools/eval/xa_eval_t21_tests.aln tests/tools/eval/xa_eval_t21a_tests.aln
AIR_EVAL_MODULES := $(addprefix tools/air_eval/xa_air_eval_,core.aln mem.aln exec.aln builtins.aln t21.aln selftest.aln) tools/xa_air_eval.aln
# alien-run source shards, in concatenation order: utilities/portability/discovery/cache-keys core, binary cache +
# compile/exec + CLI parsing + self-test suite, then the tools/xa_run.aln CLI driver.
RUN_MODULES := lib/devtools/mod_path.aln lib/devtools/import_scan.aln $(addprefix tools/run/xa_run_,core.aln exec.aln) tools/xa_run.aln
OPT_MODULES := lib/devtools/mod_path.aln $(addprefix tools/opt/xa_opt_,core.aln pure.aln laws_verify.aln egraph.aln rewrite.aln lean.aln selftest_a.aln selftest_b.aln selftest_t12.aln t15.aln t18b.aln t21.aln t21a.aln selftest_t15.aln t18.aln selftest_t18.aln selftest_t18b.aln selftest_t21.aln selftest_t21a.aln guard.aln) tools/xa_opt.aln
T9C_MODULES := $(addprefix tools/t9c/xa_t9c_,types.aln audit.aln)
VERIFY_MODULES := $(addprefix tools/verify/xa_verify_,parse.aln t12.aln t15.aln t18.aln t18a.aln t18b.aln t21.aln t21c.aln t21a.aln audit.aln kernel.aln vc.aln vc_eval.aln traits.aln t9c_raw.aln equiv.aln) $(addprefix tests/tools/verify/xa_verify_,selftest.aln t12_selftest.aln t15_selftest.aln t18_selftest.aln t18a_selftest.aln t18b_selftest.aln t21_selftest.aln t21c_selftest.aln t21a_selftest.aln) tools/xa_verify.aln
VERIFY_MODULES := $(T9C_MODULES) $(VERIFY_MODULES)
LEAN_MODULES := $(addprefix tools/lean/,frontend/xa_lean_frontend.aln prelude/xa_lean_prelude_bytes.aln prelude/xa_lean_prelude.aln boxed/xa_lean_values.aln typed/xa_lean_typed.aln typed/xa_lean_contracts.aln frontend/xa_lean_modules.aln typed/xa_lean_loop_wf.aln typed/xa_lean_typed_native.aln boxed/xa_lean_pipeline.aln frontend/xa_lean_multi_value.aln traits/xa_lean_traits.aln selftest/xa_lean_selftest_runtime.aln traits/xa_lean_trait_tv_audit.aln refine/xa_lean_refine_grammar.aln refine/xa_lean_refine_desugar.aln traits/xa_lean_record_traits.aln refine/xa_lean_container_refine.aln refine/xa_lean_record_patterns.aln traits/xa_lean_effect_traits.aln traits/xa_lean_dyn_traits.aln refine/xa_lean_linear_lengths.aln refine/xa_lean_newtypes.aln selftest/xa_lean_selftest_refine.aln selftest/xa_lean_selftest_record_traits.aln selftest/xa_lean_selftest_container_refine.aln selftest/xa_lean_selftest_record_patterns.aln selftest/xa_lean_selftest_effect_traits.aln selftest/xa_lean_selftest_dyn_traits.aln selftest/xa_lean_selftest_linear_lengths.aln selftest/xa_lean_selftest_newtypes.aln selftest/xa_lean_selftest_core.aln selftest/xa_lean_selftest_and_facts.aln selftest/xa_lean_selftest_bytes.aln selftest/xa_lean_selftest_typing.aln alien_s/xa_lean_alien_s_prelude.aln alien_s/xa_lean_alien_s_parse.aln alien_s/xa_lean_alien_s_emit.aln alien_s/xa_lean_alien_s_emit_b.aln alien_s/xa_lean_alien_s_selftest.aln) tools/xa_lean.aln
LEAN_MODULES := $(T9C_MODULES) tools/verify/xa_verify_t21.aln $(LEAN_MODULES)
# alien-fmt source shards, in concatenation order: core/parser/analysis/flattening, macro folding, span-reindenting
# emitter, macro discovery, self-test suite, then the tools/xa_fmt.aln CLI driver.
FMT_MODULES := $(addprefix tools/fmt/xa_fmt_,core.aln fold.aln emit.aln discover.aln t15.aln t18.aln t18b.aln t21.aln t21a.aln selftest.aln) tools/xa_fmt.aln
IR_VERIFY_MODULES := lib/result.aln lib/checked_mods/wasm_checked.aln lib/checked_mods/elf_checked.aln tools/ir_verify/xa_irv_core.aln tools/ir_verify/xa_irv_fs_atomics.aln tools/ir_verify/xa_ir_verify_r2_03.aln $(addprefix tools/ir_verify/xa_irv_,dataflow.aln encoder.aln air.aln mir_pkvec.aln mir.aln mir_step.aln mir_policy.aln mir_interproc.aln a64.aln a64_csp.aln a64_csp_b.aln a64_csp_bind.aln a64_tier2.aln a64_frame.aln a64_frame_b.aln a64_hof.aln ct_air.aln ct.aln ct_a64.aln ct_zc.aln ct_leaf.aln ct_leaf_a64.aln ct_leaf_shim.aln ct_leaf_pin.aln ct_leaf_open.aln ct_guard.aln fs_p3.aln) $(addprefix tests/ir_verify/xa_irv_,tests_neg_a.aln tests_neg_b.aln tests_neg_c.aln tests_policy.aln tests_pkvec.aln tests_nhr.aln tests_a64.aln tests_a64_b.aln tests_a64_csp.aln) $(addprefix tools/ir_verify/xa_irv_,elf_bind.aln fpre_t2.aln) $(addprefix tools/ir_verify/fs/xa_irv_,fs_ffi.aln fs_p3_b.aln fs_p3_c.aln fs_lanes.aln) $(addprefix tools/ir_verify/xa_irv_,fpre.aln fs_priv.aln fs_priv_b.aln) $(addprefix tests/ir_verify/xa_irv_,tests_sip.aln tests_leaf.aln tests_a64_hof.aln) tools/ir_verify/xa_irv_fs_win64.aln tools/ir_verify/xa_irv_fs_coff_obj.aln tests/ir_verify/xa_irv_tests_win64_enc.aln tools/ir_verify/xa_irv_fs_v256.aln tools/ir_verify/xa_irv_fs_v512.aln tools/ir_verify/xa_irv_fs_static.aln tools/ir_verify/xa_irv_fs_static_obj.aln tools/ir_verify/fs/xa_irv_fs_abi.aln tools/ir_verify/xa_irv_fs_array_dom.aln tools/ir_verify/xa_irv_fs_array_step.aln tools/ir_verify/xa_irv_fs_array_call.aln tools/ir_verify/xa_irv_fs_array.aln tests/ir_verify/xa_irv_tests_fs_static.aln tests/ir_verify/xa_irv_tests_fs_abi.aln tests/ir_verify/xa_irv_tests_fs_ffi.aln tests/ir_verify/xa_irv_tests_fs_lanes.aln tests/ir_verify/xa_irv_tests_fs_v512.aln tests/ir_verify/xa_irv_tests_fs_a64_neon.aln tests/ir_verify/xa_irv_tests_fs_v256.aln tests/ir_verify/xa_irv_tests_fs_array_fuzz.aln tests/ir_verify/xa_irv_tests_fs_array.aln tools/ir_verify/cstruct/xa_irv_air_cstruct.aln tools/ir_verify/xa_irv_validators.aln tests/ir_verify/xa_irv_tests_validators.aln tools/ir_verify/xa_irv_wasm_fs.aln tools/ir_verify/xa_irv_wasm_fs_br.aln tests/ir_verify/xa_irv_tests_wasm_fs.aln tools/ir_verify/xa_irv_selftest.aln tools/xa_ir_verify.aln
# alien CLI source shards, in concatenation order: core/parsing, daemon/JIT, compile/eval-fast, import/macro bundler,
# verification/pruner/streams, then the tools/xa_cli.aln driver.
CLI_MODULES := lib/devtools/mod_path.aln lib/devtools/import_scan.aln lib/devtools_mods/diag_json.aln tools/common/xa_make_scan.aln tools/common/xa_diag_json_escape.aln $(addprefix tools/alien_cli/xa_cli_,core.aln freestanding.aln warn_unreach.aln opt_notes.aln daemon_jit.aln compile.aln compile_b.aln run_cache.aln bundle.aln verify.aln batch.aln) tools/xa_cli.aln
# self-test source shards, in concatenation order: core/helpers, phase 0 scaffolding, phases 1-8,
# phases 9-13, phases 14-15, phases 16-17, phases 18+, then the tools/xa_self_test.aln CLI driver.
SELF_TEST_MODULES := lib/devtools/size_lint.aln tools/common/xa_make_scan.aln $(addprefix tools/self_test/xa_st_,core.aln phase0.aln phases1_8.aln phases9_13.aln phases14_15.aln phases16_17.aln phases18plus.aln t21c.aln t21a.aln) tools/xa_self_test.aln
# alien-fuzz source shards, in concatenation order: Wave-T18 generator/validator shard, then tools/xa_fuzz.aln driver.
FUZZ_MODULES := tools/fuzz/xa_fuzz_t18.aln tools/fuzz/xa_fuzz_t21.aln tools/fuzz/xa_fuzz_a64.aln tools/xa_fuzz.aln

# Cache primitives. Test the host once in Make, rather than probing GNU/BSD options on every cache access.
ifeq ($(HOST_OS),Darwin)
define CACHE_OS_SH
_st_ua() { _ua=$$(stat -f '%u:%Mp%Lp' -- "$$@") && printf '%s\n' "$$_ua" | sed 's/:0*\([0-7]\)/:\1/'; }; \
_st_u() { stat -f %u -- "$$1"; }; \
_st_sz() { stat -f %z -- "$$1"; }; \
_sha_raw() { shasum -a 256 -- "$$@"; }; \
_comp_id() { :; }; \
_apple_link() { \
	case "$$1" in /tmp|/var) ;; *) return 1;; esac; \
	[ "$$(_st_u "$$1")" = 0 ] || return 1; \
	case "$$(readlink "$$1")" in "private$$1"|"/private$$1") ;; *) return 1;; esac; \
	for _priv in /private "/private$$1"; do \
		[ -d "$$_priv" ] && [ ! -L "$$_priv" ] && [ "$$(_st_u "$$_priv")" = 0 ] || return 1; \
	done; }; \
_rp_finish() { printf '%s\n' "$$1"; }
endef
else
define CACHE_OS_SH
_st_ua() { stat -c '%u:%a' -- "$$@"; }; \
_st_u() { stat -c %u -- "$$1"; }; \
_st_sz() { stat -c %s -- "$$1"; }; \
_sha_raw() { sha256sum -- "$$@"; }; \
_comp_id() { stat -Lc '%d.%i.%s.%y.%z' -- "$$1"; }; \
_apple_link() { return 1; }; \
_rp_finish() { realpath -m -- "$$1"; }
endef
endif

# Walk even components later canceled by '..', and lstat dangling links too. The walk also handles missing
# parents on BSD, whose realpath has no -m. On Linux retain GNU realpath for the final canonicalization.
define CACHE_PORTABLE_SH
$(CACHE_OS_SH); \
_cm_d() { chmod -- u=rwx,go=,a-st "$$1"; }; \
_sha256() { \
	if [ "$$#" = 0 ]; then _raw=$$(_sha_raw); else _raw=$$(_sha_raw < "$$1"); fi || return 1; \
	_sum=$${_raw%% *}; \
	case "$$_sum" in ''|*[!0-9a-f]*) return 1;; esac; \
	[ "$${#_sum}" = 64 ] && printf '%s\n' "$$_sum"; }; \
_hash_files() { for _hf do _sha256 "$$_hf" || return 1; done; }; \
_rp_m() ( \
	[ -n "$$1" ] || exit 1; \
	case "$$1" in /*) _rest=$$1;; *) _cwd=$$(pwd -P) || exit 1; _rest=$$_cwd/$$1;; esac; \
	_p=; while [ -n "$$_rest" ]; do \
		_piece=$${_rest%%/*}; case "$$_rest" in */*) _rest=$${_rest#*/};; *) _rest=;; esac; \
		case "$$_piece" in ''|.) continue;; ..) _p=$${_p%/*}; continue;; esac; \
		_nx=$$_p/$$_piece; \
		if [ -L "$$_nx" ]; then _apple_link "$$_nx" || exit 1; _nx=/private$$_nx; fi; \
		if [ -n "$$_rest" ] && [ -e "$$_nx" ] && [ ! -d "$$_nx" ]; then exit 1; fi; \
		_p=$$_nx; \
	done; _rp_finish "$${_p:-/}" ); \
_cache_parents_safe() ( \
	_parent=$${1%/*}; _owner=$$2; set --; \
	while :; do \
		_parent=$${_parent:-/}; \
		[ ! -L "$$_parent" ] || return 1; \
		if [ -d "$$_parent" ]; then set -- "$$@" "$$_parent"; elif [ -e "$$_parent" ]; then return 1; fi; \
		[ "$$_parent" != / ] || break; _parent=$${_parent%/*}; \
	done; \
	_modes=$$(_st_ua "$$@" 2>/dev/null) || return 1; \
	for _mode in $$_modes; do \
		case "$${_mode%:*}" in 0|"$$_owner") ;; *) return 1;; esac; \
		_bits=$$((0$${_mode#*:})); \
		[ $$((_bits & 002)) = 0 ] || [ $$((_bits & 01000)) != 0 ] || return 1; \
	done ); \
_cache_dir_ready() { [ -d "$$1" ] && [ ! -L "$$1" ] && [ "$$(_st_ua "$$1" 2>/dev/null)" = "$$2:700" ]; }; \
_cache_dir_create() { \
	[ ! -L "$$1" ] && _cache_parents_safe "$$1" "$$2" || return 1; \
	if [ ! -e "$$1" ]; then (umask 077; mkdir -p -m u=rwx,go=,a-st -- "$$1") || return 1; fi; \
	_cache_dir_ready "$$1" "$$2" && return 0; \
	( cd -P -- "$$1" && [ "$$1" -ef . ] && [ ! -L "$$1" ] || exit 1; \
	  case "$$(_st_ua .)" in "$$2:700") ;; "$$2:2700") _cm_d .;; *) exit 1;; esac ) || return 1; \
	_cache_dir_ready "$$1" "$$2"; }; \
_cache_dir_error() ( \
	printf '%s must be a user-owned mode-0700 non-symlink directory: %s' "$$1" "$$2" >&2; \
	if _dp=$$(_rp_m "$$2") && [ -d "$$_dp" ] && _duid=$$(id -u) && \
	   _cache_parents_safe "$$_dp" "$$_duid" && _da=$$(_st_ua "$$_dp") && \
	   [ "$${_da%:*}" = "$$_duid" ] && [ "$${_da#*:}" != 700 ]; then \
		_q=$$(printf '%s' "$$2" | sed "s/'/'\\\\''/g"); \
		printf " (mode %04o). Fix with: chmod -- u=rwx,go=,a-st '%s'" "0$${_da#*:}" "$$_q" >&2; \
	fi; printf '\n' >&2; )
endef

# Shell helpers for the build/XAO caches (expanded at the top of each cache recipe).
#  cache_mark DIR FRESH: atomically drop the ownership marker .alien-cache-marker (mode 600 whatever the caller's umask,
#     so alien-link accepts the cache dir) that `make clean-cache` requires, only when the Makefile just created DIR
#     (FRESH=1) or DIR is empty / holds nothing but cache-shaped entries.
#  cache_store SRC DEST: atomically publish DEST.sha256 BEFORE DEST (mode 755) so concurrent `make -j` readers never see
#     an entry without its verified sidecar.
#  cache_fetch ENTRY DEST TMPL [refresh]: install only verified bytes; refresh an identical leaf target's mtime
#     only when requested, so an unchanged compiler (or CLI used by the runner) never invalidates dependents.
#  comp_sha COMPILER CACHE_DIR: memoize only where stat exposes nanosecond mtime and ctime (GNU).
define CACHE_SH
$(CACHE_PORTABLE_SH); \
cache_init() { \
	[ "$(NO_CACHE)" = 0 ] && cache_dir=$$(_rp_m "$$cache_dir") && [ "$$cache_dir" != / ] || return 1; \
	uid=$$(id -u) || return 1; fresh=0; [ -e "$$cache_dir" ] || fresh=1; \
	_cache_dir_create "$$cache_dir" "$$uid" || return 1; cache_mark "$$cache_dir" "$$fresh"; }; \
cache_mark() { _d="$$1"; { [ -e "$$_d/.alien-cache-marker" ] || [ -L "$$_d/.alien-cache-marker" ]; } && return 0; if [ "$$2" != 1 ]; then for _e in "$$_d"/* "$$_d"/.[!.]*; do [ -e "$$_e" ] || [ -L "$$_e" ] || continue; case "$${_e##*/}" in compiler-*|tool-*|render-stamps|scripts|derived|.comp-sha*|.tmp.*) ;; *) return 0;; esac; done; fi; _mt=$$(mktemp "$$_d/.tmp.mark.XXXXXX") || return 0; if ( umask 077; printf 'alien cache directory created by the Makefile; make clean-cache may delete it\n' > "$$_mt" ) && chmod -- 0600 "$$_mt" && mv -f -- "$$_mt" "$$_d/.alien-cache-marker"; then _mt=""; else rm -f -- "$$_mt"; _mt=""; fi; return 0; }; \
cache_store() { \
	_cache_dir_ready "$$cache_dir" "$$uid" || return 1; \
	[ ! -d "$$2" ] && [ ! -d "$$2.sha256" ] || return 1; \
	ctmp=$$(mktemp "$$cache_dir/.tmp.XXXXXX") || return 1; \
	stmp=$$(mktemp "$$cache_dir/.tmp.XXXXXX") || { rm -f -- "$$ctmp"; ctmp=""; return 1; }; \
	if cp -p -- "$$1" "$$ctmp" && chmod -- 0755 "$$ctmp" && stored_sha=$$(_sha256 "$$ctmp") && \
	   printf '%s\n' "$$stored_sha" > "$$stmp" && mv -f -- "$$stmp" "$$2.sha256"; then \
		stmp=""; if mv -f -- "$$ctmp" "$$2"; then ctmp=""; return 0; fi; rm -f -- "$$2.sha256"; \
	fi; [ -z "$$ctmp" ] || rm -f -- "$$ctmp"; [ -z "$$stmp" ] || rm -f -- "$$stmp"; ctmp=""; stmp=""; return 1; }; \
cache_fetch() { \
	[ -f "$$1" ] && [ ! -L "$$1" ] && [ -x "$$1" ] && [ "$$(_st_u "$$1" 2>/dev/null)" = "$$uid" ] || return 1; \
	_error="failed to install cache entry $$1 at $$2"; \
	if tmp=$$(mktemp "$$3") && cp -P -- "$$1" "$$tmp" 2>/dev/null && [ ! -L "$$tmp" ]; then \
		if [ ! -f "$$1.sha256" ] || [ -L "$$1.sha256" ] || \
		   ! _got=$$(_sha256 "$$tmp") || [ "$$(cat -- "$$1.sha256" 2>/dev/null)" != "$$_got" ]; then \
			_error="entry $$1 failed its sha256 check (missing/corrupt sidecar)"; \
		elif [ -f "$$2" ] && [ ! -L "$$2" ] && [ "$$(_st_ua "$$2" 2>/dev/null)" = "$$uid:755" ] && cmp -s "$$tmp" "$$2"; then \
			if { [ "$${4:-}" != refresh ] || touch -c -- "$$2"; } && rm -f -- "$$tmp"; then tmp=""; return 0; fi; \
		elif [ ! -d "$$2" ] && chmod -- 0755 "$$tmp" && mv -f -- "$$tmp" "$$2"; then tmp=""; return 0; fi; \
	fi; \
	if [ -n "$$tmp" ] && rm -f -- "$$tmp"; then tmp=""; fi; \
	printf '[CACHE] %s; rebuilding\n' "$$_error" >&2; return 1; }; \
comp_sha() { \
	_cid=$$(_comp_id "$$1" 2>/dev/null | tr ' :+/' '____'); \
	[ -n "$$_cid" ] || { _sha256 "$$1"; return; }; _cf="$$2/.comp-sha.$$_cid"; \
	if [ -f "$$_cf" ] && [ ! -L "$$_cf" ]; then \
		_cs=$$(cat -- "$$_cf" 2>/dev/null || true); case "$$_cs" in *[!0-9a-f]*) ;; *) \
			if [ "$${#_cs}" = 64 ]; then printf '%s\n' "$$_cs"; return 0; fi;; esac; \
	fi; \
	_cs=$$(_sha256 "$$1") || return 1; _ct=$$(mktemp "$$2/.tmp.cs.XXXXXX" 2>/dev/null || true); \
	if [ -n "$$_ct" ]; then \
		if ! { printf '%s\n' "$$_cs" > "$$_ct" && chmod -- 0600 "$$_ct" && mv -f -- "$$_ct" "$$_cf"; }; then rm -f -- "$$_ct"; fi; \
		_ct=""; \
	fi; printf '%s\n' "$$_cs"; }
endef

TOOL_PATH := $(CURDIR)/build:$$HOME/.local/bin:$$HOME/.local/lean4/bin:$$HOME/.elan/bin:$$HOME/.cargo/bin:$$PATH

# Shell helpers for the shared derived cache (expanded at the top of each derived-cache recipe). DERIVED_CACHE_DIR is
# exported, so the recipes read it from the environment and a path holding shell metacharacters is never re-expanded.
#  derived_dir SUB: print a prepared mode-0700 $DERIVED_CACHE_DIR/SUB owned by this user, or nothing when the cache is
#     bypassed (NO_CACHE=1, $ALIEN_NO_DERIVED_CACHE=1, $ALIEN_SCRIPT_NO_CACHE=1) or the directory is unusable. It drops
#     the .alien-cache-marker that `make clean-cache` requires only into a directory holding nothing but cache entries.
#  derived_fetch ENTRY DEST TMPL: install ENTRY into DEST by atomic rename, only when its 64-hex ENTRY.sha256 sidecar
#     matches the bytes actually copied.
#  derived_store SRC ENTRY: copy first, then hash the copy, and publish ENTRY.sha256 BEFORE ENTRY, so a concurrent
#     reader never sees an entry whose sidecar is missing, stale or unverifiable.
#  derived_trim DIR KEEP: drop the least recently modified entries of DIR beyond KEEP, each with its sidecar.
define DERIVED_SH
$(CACHE_PORTABLE_SH); \
derived_dir() { \
	if [ "$(NO_CACHE)" != 0 ] || [ "$${ALIEN_NO_DERIVED_CACHE:-0}" = 1 ] || [ "$${ALIEN_SCRIPT_NO_CACHE:-0}" = 1 ]; then return 0; fi; \
	_dc=$$(_rp_m "$${DERIVED_CACHE_DIR:-}" 2>/dev/null) && [ "$$_dc" != / ] || return 0; \
	_du=$$(id -u) || return 0; _fresh=0; [ -e "$$_dc" ] || _fresh=1; \
	_cache_dir_create "$$_dc" "$$_du" && _cache_dir_create "$$_dc/$$1" "$$_du" || return 0; \
	derived_mark "$$_dc" "$$_fresh"; printf '%s' "$$_dc/$$1"; }; \
derived_mark() { { [ -e "$$1/.alien-cache-marker" ] || [ -L "$$1/.alien-cache-marker" ]; } && return 0; \
	if [ "$$2" != 1 ]; then \
		for _e in "$$1"/* "$$1"/.[!.]*; do [ -e "$$_e" ] || [ -L "$$_e" ] || continue; \
			case "$${_e##*/}" in assemble|templates|render|doclinks|.tmp.*) ;; macros) [ ! -L "$$_e" ] && [ -f "$$_e/.alien-cache-marker" ] && [ ! -L "$$_e/.alien-cache-marker" ] || return 0 ;; *) return 0;; esac; \
		done; \
	fi; \
	_mt=$$(mktemp "$$1/.tmp.mark.XXXXXX" 2>/dev/null) || return 0; \
	if ( umask 077; printf 'alien cache directory created by the Makefile; make clean-cache may delete it\n' > "$$_mt" ) && chmod -- 0600 "$$_mt" && mv -f -- "$$_mt" "$$1/.alien-cache-marker"; then _mt=""; else rm -f -- "$$_mt"; _mt=""; fi; \
	return 0; }; \
derived_fetch() { { [ -n "$$1" ] && [ -f "$$1" ] && [ ! -L "$$1" ] && [ -f "$$1.sha256" ] && [ ! -L "$$1.sha256" ] && [ ! -L "$$2" ]; } || return 1; \
	_want=$$(cat -- "$$1.sha256" 2>/dev/null) || _want=""; \
	case "$$_want" in *[!0-9a-f]*|"") return 1 ;; esac; \
	[ "$${#_want}" = 64 ] || return 1; \
	dtmp=$$(mktemp "$$3") || return 1; \
	if cp -P -- "$$1" "$$dtmp" && [ ! -L "$$dtmp" ] && _got=$$(_sha256 "$$dtmp") && [ "$$_want" = "$$_got" ] && chmod -- 0644 "$$dtmp" && mv -f -- "$$dtmp" "$$2"; then dtmp=""; return 0; fi; \
	rm -f -- "$$dtmp"; dtmp=""; echo "[CACHE] derived entry $$1 failed its sha256 check; regenerating" >&2; return 1; }; \
derived_store() { { [ -n "$$2" ] && [ -f "$$1" ] && [ ! -L "$$1" ]; } || return 1; _sd=$$(dirname -- "$$2"); \
	s1=$$(mktemp "$$_sd/.tmp.XXXXXX") || return 1; \
	s2=$$(mktemp "$$_sd/.tmp.XXXXXX") || { rm -f -- "$$s1"; s1=""; return 1; }; \
	if cp -- "$$1" "$$s2" && chmod -- 0600 "$$s1" "$$s2" && _sha256 "$$s2" > "$$s1" && mv -f -- "$$s1" "$$2.sha256"; then \
		s1=""; if mv -f -- "$$s2" "$$2"; then s2=""; return 0; fi; rm -f -- "$$2.sha256"; \
	fi; \
	[ -z "$$s1" ] || rm -f -- "$$s1"; [ -z "$$s2" ] || rm -f -- "$$s2"; s1=""; s2=""; return 1; }; \
derived_trim() { { [ -n "$$1" ] && [ -d "$$1" ] && [ ! -L "$$1" ]; } || return 0; \
	_n=$$(ls -1 -- "$$1" 2>/dev/null | grep -c '\.aln$$' || true); \
	[ "$$_n" -gt "$$2" ] || return 0; \
	ls -1t -- "$$1" 2>/dev/null | grep '\.aln$$' | tail -n +$$(($$2 + 1)) | while IFS= read -r _f; do \
		case "$$_f" in ''|.*) continue;; esac; rm -f -- "$$1/$$_f" "$$1/$$_f.sha256"; \
	done; return 0; }
endef

# Keep cache paths from make overrides as shell data. The environment and the command line reach the shell on their own;
# an extra makefile must `export` its BUILD_CACHE_DIR, XAO_CACHE_DIR or STDLIB_CACHE_DIR, or recipes use the defaults.
define SCRIPT_CACHE_SH
$(CACHE_SH); cache_dir="$${BUILD_CACHE_DIR:-.build_cache}"; \
if cache_init && _cache_dir_create "$$cache_dir/scripts" "$$uid"; then export ALIEN_SCRIPT_CACHE="$$cache_dir/scripts"; \
else unset ALIEN_SCRIPT_CACHE; export ALIEN_SCRIPT_NO_CACHE=1; fi
endef

# Verification recipes invoke alien-run directly, which validates its implicit script cache.
# render-src requires a physical mode-0700 stamp directory. Fall back to fresh stamps when the cache is unusable.
define run-render-src
set -eu; $(SCRIPT_CACHE_SH); force=; \
if [ "$(NO_CACHE)" = 0 ] && _cache_dir_ready "$$cache_dir" "$${uid:-}" && _cache_dir_create "$$cache_dir/render-stamps" "$$uid"; then \
	rst="$$cache_dir/render-stamps"; \
else \
	rraw=$$(mktemp -d); trap 'rm -rf -- "$$rraw"' EXIT; trap 'exit 1' HUP INT TERM; _cm_d "$$rraw"; rst=$$(_rp_m "$$rraw"); force=--force; \
fi; \
PATH="$(TOOL_PATH)" RENDER_BIN=build/alien-render STAMP_DIR="$$rst" ./tools/scripts/render-src.aln $$force -j "$(RENDER_JOBS)"
endef

.PHONY: all test-tutorial check deps compiler compiler-fast stdlib-cache tools windows-host render-src render-examples test test-quick test-quick-without-db test-mt test-air-m5a test-lib test-lib-fast test-web test-mvc test-mvc-fast test-surface test-acr test-acr-a64 verify-acr verify-tv test-tv verify-mvc verify-os verify-os-typed-extract verify-os-extract verify-os-unified-extract verify-alien-s-extract verify-hw-leaves verify-os-capstone test-alienfs test-alienfs-hw-storage test-alienfs-hw-storage-release test-alienfs-modularity test-alienfs-extensions test-alienfs-desktop-sync test-os-desktop-browser bench-alienfs verify-alienfs verify-aliennet test-aliennet bench-aliennet verify-alienboot bench-alienboot verify-alienhal test-os-hal bench-alienhal test-os-unified test-os-capstone test-os-capstone-v21 test-os-capstone-pq test-os-capstone-aosw1 test-os-capstone-aosw3 test-os-capstone-aosw4 test-os-capstone-dyn-pkg test-os-uk-web verify-interlock verify-ml crypto-extract verify-crypto-lean verify-crypto bench-acr fuzz verify run-verify-core examples bench update-bench-docs record-bench-history check-bench-regressions sync-doc-links bootstrap stage0-smoke stage0-verify assemble air-m2-selftest air-m3-selftest air-m4b-selftest air-m4b-jit-selftest air-m5a-selftest air-m5b-selftest air-m6-selftest air-m6-selfhost check-deps check-test-hygiene check-ci-coverage check-lean-extraction check-pre-push install-hooks check-perf-guard check-perf-guard-quick check-perf-guard-diff check-perf-guard-coverage check-ci-perf score-tradeoff bisect-perf-guard setup-deps setup-git-merge clean clean-cache test-db test-db-mobile test-audio-rt verify-audio-rt test-game verify-game verify-db-mutants verify-db-mobile-mutants verify-media-mutants verify-game-mutants verify-touch-mutants verify-touch-kit-mutants games-site test-dw test-touch test-touch-kit test-touch-native-codegen test-browser test-browser-macos test-ml-cpu test-ml-serve test-ml-fsm test-ml-serve-scale-abba test-ml-train test-ml-dw-gpu ml-h100-vit-mm-check test-sanitizers verify-web-core verify-wave6 verify-wave7 verify-wave75 verify-wave8 verify-db verify-core-bind verify-db-mobile verify-media verify-dw verify-playground verify-touch verify-touch-kit verify-browser verify-browser-render verify-contracts verify-domains verify-zstd verify-codec verify-f32-math verify-swiss-map verify-wire-checked verify-dns-checked verify-ws-checked verify-asn1-checked verify-quic-checked verify-tls13-checked verify-http2-checked verify-cbor-checked verify-proto-checked verify-msgpack-checked verify-jwt-checked verify-http1-checked verify-uri-checked verify-pem-checked verify-x509-checked verify-cose-checked verify-multipart-checked verify-ssh-checked verify-elf-checked verify-png-checked verify-tar-checked verify-zip-checked verify-gzip-checked verify-xaoa-checked verify-gif-checked verify-wav-checked verify-bmp-checked verify-webp-checked verify-zstd-checked verify-lz4-checked verify-flac-checked verify-jpeg-checked verify-bzip2-checked verify-xz-checked verify-ttf-checked verify-pe-checked verify-snappy-checked verify-macho-checked verify-sqlite-checked verify-ogg-checked verify-mp4-checked verify-pcap-checked verify-net-pkt-checked verify-rtp-rtcp-checked verify-pgwire-checked verify-brotli-checked verify-tiff-checked verify-mqtt-checked verify-parquet-checked verify-ebml-checked verify-pdf-checked verify-resp-checked verify-arrow-ipc-checked verify-mysql-checked verify-tv-x86 test-tv-x86 verify-tv-validators verify-fsm verify-os-ui test-os-desktop test-media bench-media test-os-unified-a64 test-os-wasm verify-os-whole-access test-os-whole-access verify-alienvault test-os-vault test-otel-compiler test-otel-runtime test-otel test-pgo verify-otel verify-train verify-vlm verify-moe verify-dw-gpu verify-typed-support verify-typed-pilot verify-provenance test-moe bench-moe test-repo-template deploy-oss-playground check-oss-playground-drift

all: build/alien-compiler tools
ifeq ($(NO_RENDER),0)
all: render-src
endif

render-examples: render-src
# Both goals share one renderer invocation; parallel `make all render-src` must not run it twice.
render-src: build/alien-compiler build/alien build/alien-render build/alien-run
	@$(run-render-src)

# Cross-build the native Windows x64 tools into build/windows-host (about five minutes and 10 GiB for the compiler). It
# stops at COFF objects unless WINDOWS_HOST_FLAGS names a linker: --linker <lld-link> --lib-path <dir> [--tag vX.Y.Z].
# An earlier result is exchanged for the new one only when that is complete.
WINDOWS_HOST_FLAGS ?=
windows-host: build/alien-compiler build/alien build/alien-run build/xa_compiler_all.aln build/xa_fmt_all.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/prepare_windows_host.aln -- \
		--out build/windows-host --replace $(WINDOWS_HOST_FLAGS)

build:
	@mkdir -p build

# An explicit compiler goal checks the cache even when the target is up to date; NO_CACHE=1 re-verifies the fixed point.
# COMPILER_CACHE_SEED=1 with NO_CACHE=1 still never reads the cache, but stores the verified compiler for later hits.
COMPILER_CACHE_SEED ?= 0
compiler: build/alien-compiler
ifneq ($(filter compiler,$(MAKECMDGOALS)),)
.PHONY: force-compiler
COMPILER_FORCE := force-compiler
endif

# Prebuild opt-in Linux FD-anchored HMAC stdlib XAOA + ALNXIS1 cache (`make stdlib-cache`).
STDLIB_CACHE_DIR ?= $(HOME)/.cache/alien-stdlib
stdlib-cache: build/alien-compiler build/alien build/alien-link
	@set -eu; $(CACHE_PORTABLE_SH); \
	for v in NO_CACHE ALIEN_NO_STDLIB_CACHE ALIEN_NO_DERIVED_CACHE ALIEN_NO_MOD_CACHE ALIEN_SCRIPT_NO_CACHE; do \
		eval "val=\$${$$v:-0}"; if [ "$$val" = 1 ] || { [ "$$v" = NO_CACHE ] && [ "$(NO_CACHE)" != 0 ]; }; then \
			echo "[SKIP] stdlib-cache: disabled by $$v=1 (zero cache I/O)"; exit 0; fi; \
	done; \
	_sc_dir=$$(_rp_m "$${STDLIB_CACHE_DIR-$$HOME/.cache/alien-stdlib}") && [ "$$_sc_dir" != / ] && _cache_dir_create "$$_sc_dir" "$$(id -u)" \
		|| { _cache_dir_error STDLIB_CACHE_DIR "$${STDLIB_CACHE_DIR-$$HOME/.cache/alien-stdlib}"; exit 1; }; \
	build/alien-link --prebuild-stdlib --stdlib-cache "$$_sc_dir" --stdlib-root lib --compiler "$(COMPILER)" --cli-bin build/alien -O2 --workers "$(XAO_WORKERS)"

# Incremental per-module .xao dev build of the compiler (cross-file macros + .xao cache). COMPILER_MODULES form one
# package, so each unit compiles from a build/.compiler-fast copy whose column-0 `(def- ` heads are public. The path is
# stable because .xao object ids hash it. compiler_fast_xao_test.aln rejects a copy that changes anything else.
compiler-fast: build/alien-compiler-fast

build/alien-compiler-fast: $(COMPILER_MODULES) | build build/alien-link
	@set -eu; \
	if [ ! -x "$(BOOTSTRAP_BIN)" ]; then \
		echo "No native bootstrap compiler found; run 'make bootstrap' once on a fresh machine."; \
		exit 1; \
	fi; \
	stage=""; tmp=""; \
	trap '[ -z "$$tmp" ] || rm -f -- "$$tmp"; [ -z "$$stage" ] || rm -rf -- "$$stage"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	$(CACHE_SH); stage=$$(mktemp -d); _cm_d "$$stage"; \
	if [ "$(NO_CACHE)" = 0 ] && [ "$(HOST_OS)" != Darwin ]; then \
		xao_dir=$$(_rp_m "$${XAO_CACHE_DIR-$$HOME/.cache/alien-xao}") && [ "$$xao_dir" != / ] \
			|| { _cache_dir_error XAO_CACHE_DIR "$${XAO_CACHE_DIR-$$HOME/.cache/alien-xao}"; exit 1; }; \
		xfresh=0; [ -e "$$xao_dir" ] || xfresh=1; \
		_cache_dir_create "$$xao_dir" "$$(id -u)" || { _cache_dir_error XAO_CACHE_DIR "$$xao_dir"; exit 1; }; \
		cache_mark "$$xao_dir" "$$xfresh"; \
	else \
		xao_dir="$$stage/.xao_cache"; \
	fi; \
	for m in $(COMPILER_MODULES); do \
		unit="build/.compiler-fast/$$m"; mkdir -p -- "$${unit%/*}"; tmp=$$(mktemp "$$unit.XXXXXX"); \
		sed 's/^(def- /(def /' "$$m" > "$$tmp"; \
		if cmp -s "$$tmp" "$$unit"; then rm -f -- "$$tmp"; else mv -f -- "$$tmp" "$$unit"; fi; \
		tmp=""; printf '%s/%s\n' "$(CURDIR)" "$$unit"; \
	done > "$$stage/compiler.manifest"; \
	build/alien-link --manifest "$$stage/compiler.manifest" --out-elf "$$stage/alien-compiler-fast" --compiler "$(BOOTSTRAP_BIN)" --cache-dir "$$xao_dir" --workers "$(XAO_WORKERS)"; \
	tmp=$$(mktemp build/.cfast.XXXXXX); \
	cp -p -- "$$stage/alien-compiler-fast" "$$tmp" && chmod -- 0755 "$$tmp" && mv -f -- "$$tmp" "$@"; \
	tmp=""

ifdef DARWIN_HOST
# Native macOS Apple Silicon Stage-1 -> Stage-2 -> Stage-3: each stage compiles build/xa_compiler_all.aln plus the
# `--call` dispatcher (COMPILER_MAIN) to an arm64 Mach-O object with xa-compile-air-obj-cli and links it with clang;
# the fixed point is exact Mach-O object identity, stage2.o == stage3.o.
# One compile is enough when the compiler that ran turns this source into BOOTSTRAP_OBJ byte for byte, and linking that
# object with the link command of the stages gives the compiler that ran, byte for byte: Stage-2 and Stage-3 would run
# the same program on the same source again. The file from that link is installed. It has the file name of the compiler
# that ran, because the code signature holds the name. Without DARWIN_ONE_COMPILE=1, or when anything differs, all three
# stages run. The log names the path, and a difference also raises a warning on GitHub.
define darwin-one-compile
one_compile() { \
	if [ "$(DARWIN_ONE_COMPILE)" != 1 ] || [ -z "$(BOOTSTRAP_OBJ)" ]; then \
		echo "[stages] three compiles: the one-compile proof needs DARWIN_ONE_COMPILE=1 and BOOTSTRAP_OBJ"; return 1; \
	fi; \
	_bin="$(BOOTSTRAP_BIN)"; _same="$$stages/same/$${_bin##*/}"; _why=; \
	if ! cmp -- "$(BOOTSTRAP_OBJ)" "$$stages/stage1.o"; then _why="Stage-1 differs from $(BOOTSTRAP_OBJ)"; \
	elif ! { mkdir -- "$$stages/same" && $(DARWIN_LINK) "$$stages/stage1.o" -o "$$_same" $(DARWIN_LDFLAGS) && cmp -- "$(BOOTSTRAP_BIN)" "$$_same"; }; then \
		_why="Stage-1 does not link to the bytes of $(BOOTSTRAP_BIN)"; \
	fi; \
	if [ -n "$$_why" ]; then \
		echo "[stages] three compiles: $$_why"; \
		[ -z "$${GITHUB_ACTIONS:-}" ] || echo "::warning::$$_why, so all three stages of the native compiler run"; return 1; \
	fi; \
	echo "[stages] one compile: Stage-1 == $(BOOTSTRAP_OBJ), and it links to the compiler that built it"; }
endef

define compiler-stages
$(darwin-one-compile); \
printf '%s\n' "$<" "$(COMPILER_MAIN)" > "$$stages/compiler.manifest"; \
comp="$(BOOTSTRAP_BIN)"; one=; \
for s in 1 2 3; do \
	"$$comp" $(DARWIN_OBJ_CLI) $(DARWIN_COMPILER_OPT) --aln-manifest "$$stages/compiler.manifest" \
		--out-obj "$$stages/stage$$s.o" > /dev/null; \
	echo "[Stage-$$s] $$stages/stage$$s.o ($$(_st_sz "$$stages/stage$$s.o") B, built by $$comp)"; \
	if [ "$$s" = 1 ] && one_compile; then one=1; mv -- "$$_same" "$$stages/stage2"; break; fi; \
	if [ "$$s" != 3 ]; then \
		$(DARWIN_LINK) "$$stages/stage$$s.o" -o "$$stages/stage$$s" $(DARWIN_LDFLAGS); \
		comp="$$stages/stage$$s"; \
	fi; \
done; \
[ -n "$$one" ] || cmp "$$stages/stage2.o" "$$stages/stage3.o"; \
if [ -n "$$one" ]; then s12="BOOTSTRAP_OBJ == Stage-1"; \
elif cmp -s "$$stages/stage1.o" "$$stages/stage2.o"; then s12="Stage-1 == Stage-2 == Stage-3"; else s12="Stage-2 == Stage-3"; fi; \
fixed_point="Native macOS arm64 fixed point verified ($$s12 Mach-O objects)"
endef

# Include the effective compile and link commands in Mach-O keys, separate from packed ELF keys.
sh-quote = '$(subst ','"'"',$(1))'
cache-platform = _cc_ver=$$("$(DARWIN_CC)" --version 2>/dev/null) && \
	platform=$$(printf '%s\n' Darwin-arm64 "$$_cc_ver" $(call sh-quote,$(DARWIN_OBJ_CLI) $(1)) \
		$(call sh-quote,$(DARWIN_LINK) $(DARWIN_LDFLAGS)) "$${SDKROOT:-}" "$${DEVELOPER_DIR:-}" | _sha256)
else
define compiler-stages
"$(BOOTSTRAP_BIN)" --call xa-compile-air-m4b-elf-packed --aln-file-arg "$<" --out-elf "$$stages/stage1" -- --compiler-host; \
"$$stages/stage1" --call xa-compile-air-m4b-elf-packed --aln-file-arg "$<" --out-elf "$$stages/stage2" -- --compiler-host; \
"$$stages/stage2" --call xa-compile-air-m4b-elf-packed --aln-file-arg "$<" --out-elf "$$stages/stage3" -- --compiler-host; \
cmp "$$stages/stage2" "$$stages/stage3"; fixed_point="Fixed point verified"
endef
cache-platform = platform="$(HOST_OS)-$(HOST_ARCH)"
endif

build/alien-compiler: build/xa_compiler_all.aln $(COMPILER_MAIN) $(COMPILER_FORCE) | build
	@if [ ! -x "$(BOOTSTRAP_BIN)" ]; then \
		echo "No native bootstrap compiler found; run 'make bootstrap' once on a fresh machine."; \
		exit 1; \
	fi
	@set -eu; cache_dir="$${BUILD_CACHE_DIR:-.build_cache}"; cpath=""; staging=""; $(CACHE_SH); $(CACHE_TRAPS); \
	one=; compiler_key() { printf 'compiler-v3%s\n%s\n%s\n%s\n' "$${2:+-one-compile}" "$$platform" "$$1" "$$src_sha" | _sha256; }; \
	seed_init() { \
		cache_dir=$$(_rp_m "$$cache_dir") && [ "$$cache_dir" != / ] || return 1; \
		uid=$$(id -u) || return 1; fresh=0; [ -e "$$cache_dir" ] || fresh=1; \
		_cache_dir_create "$$cache_dir" "$$uid" || return 1; cache_mark "$$cache_dir" "$$fresh"; }; \
	seed=; if [ "$(NO_CACHE)" != 0 ] && [ "$(COMPILER_CACHE_SEED)" = 1 ]; then seed=1; fi; \
	if { if [ -n "$$seed" ]; then seed_init; else cache_init; fi; } && $(call cache-platform,$(DARWIN_COMPILER_OPT)) && \
	   src_sha=$$(_hash_files "$<" $(COMPILER_MAIN)) && b_sha=$$(if [ -n "$$seed" ]; then _sha256 "$(BOOTSTRAP_BIN)"; else comp_sha "$(BOOTSTRAP_BIN)" "$$cache_dir"; fi) && \
	   ckey=$$(compiler_key "$$b_sha"); then \
		cpath="$$cache_dir/compiler-$$ckey"; \
		if [ -z "$$seed" ] && cache_fetch "$$cpath" "$@" build/.cached.XXXXXX; then \
			echo "[CACHE HIT] $@ from $$cache_dir (SHA-256 checked; use NO_CACHE=1 to re-verify the fixed point)"; exit 0; \
		fi; \
		if [ -z "$$seed" ] && [ "$(DARWIN_ONE_COMPILE)" = 1 ] && okey=$$(compiler_key "$$b_sha" one) && \
		   cache_fetch "$$cache_dir/compiler-$$okey" "$@" build/.cached.XXXXXX; then \
			echo "[CACHE HIT] $@ from $$cache_dir (SHA-256 checked, one-compile proof; DARWIN_ONE_COMPILE=0 asks for all three stages)"; exit 0; \
		fi; \
	fi; \
	staging=$$(mktemp -d build/.bootstrap.XXXXXX); stages="$$staging"; $(compiler-stages); \
	if [ -n "$$cpath" ] && [ -n "$$one" ]; then ckey=$$(compiler_key "$$b_sha" one) && cpath="$$cache_dir/compiler-$$ckey" || cpath=; fi; \
	if [ -n "$$cpath" ] && cache_store "$$stages/stage2" "$$cpath" && \
	   ckey2=$$(compiler_key "$$stored_sha" "$$one") && [ "$$ckey2" != "$$ckey" ]; then \
		cache_store "$$stages/stage2" "$$cache_dir/compiler-$$ckey2" || true; \
	fi; \
	if [ -f "$@" ] && [ ! -L "$@" ] && [ -x "$@" ] && cmp -s "$$stages/stage2" "$@"; then \
		rm -f -- "$$stages/stage2"; \
	else \
		[ ! -d "$@" ] && chmod -- 0755 "$$stages/stage2" && mv -f -- "$$stages/stage2" "$@" || exit 1; \
	fi; \
	echo "[OK] $$fixed_point: $@ ($$(_st_sz "$@") B)"

ifdef DARWIN_HOST
# Native macOS tool build: an arm64 Mach-O object from the live compiler, linked with clang. The ELF entry argument
# picks only the eval variant: xa-compile-air-m4b-elf-eval maps to --eval-host (the host actor stash ops).
define build-native-tool
"$(COMPILER)" $(DARWIN_OBJ_CLI) $(DARWIN_TOOL_OPT) $(if $(filter xa-compile-air-m4b-elf-eval,$(1)),--eval-host) \
	--file "$<" --out-obj "$$staging/tool.o" > /dev/null; \
$(DARWIN_LINK) "$$staging/tool.o" -o "$$staging/tool" $(DARWIN_LDFLAGS)
endef
else
build-native-tool = "$(COMPILER)" --call "$(1)" --aln-file-arg "$<" --out-elf "$$staging/tool"
endif

CACHE_TRAPS = tmp=""; ctmp=""; stmp=""; _mt=""; _ct=""; \
trap '[ -z "$$tmp" ] || rm -f -- "$$tmp"; [ -z "$$ctmp" ] || rm -f -- "$$ctmp"; [ -z "$$stmp" ] || rm -f -- "$$stmp"; [ -z "$$_mt" ] || rm -f -- "$$_mt"; [ -z "$$_ct" ] || rm -f -- "$$_ct"; [ -z "$$staging" ] || rm -rf -- "$$staging"' EXIT; \
trap 'exit 1' HUP INT TERM

# Arguments: cache identity, ordered source inputs, build command (writes staging/tool).
define cached-tool
set -eu; cache_dir="$${BUILD_CACHE_DIR:-.build_cache}"; cpath=""; staging=""; $(CACHE_SH); $(CACHE_TRAPS); \
if cache_init && $(call cache-platform,$(DARWIN_TOOL_OPT)) && \
   c_sha=$$(comp_sha "$(COMPILER)" "$$cache_dir") && src_sha=$$(_hash_files $(2)) && \
   ckey=$$(printf 'tool-v3\n%s\n%s\n%s\n%s\n' "$$platform" "$$c_sha" "$(1)" "$$src_sha" | _sha256); then \
	cpath="$$cache_dir/tool-$$ckey"; \
	if cache_fetch "$$cpath" "$@" build/.toolc.XXXXXX $(if $(filter build/alien,$@),,refresh); then exit 0; fi; \
fi; \
staging=$$(mktemp -d build/.tool.XXXXXX); $(3); \
if [ -n "$$cpath" ]; then cache_store "$$staging/tool" "$$cpath" || true; fi; \
[ ! -d "$@" ] && mv -f -- "$$staging/tool" "$@" || { echo "error: $@ is a directory" >&2; exit 1; }
endef

compile-native-tool = $(call cached-tool,$(1),"$<",$(call build-native-tool,$(1)))

# On-demand selftest compiler (Linux-only; macOS dispatches selftests via tests/multi_target/platforms/apple/darwin_portable_test.aln):
# concatenates the shipped compiler aggregate with the evicted compiler selftest modules (never part of
# build/alien-compiler or Stage-1/2/3 bootstrap) and builds a SHA-256-cached binary in build/.
SELFTEST_COMPILER_DEP := $(if $(DARWIN_HOST),,build/alien-compiler-selftest)
.PHONY: force-selftest-dir-guard
force-selftest-dir-guard:

build/xa_compiler_selftest_all.aln: build/xa_compiler_all.aln $(COMPILER_SELFTEST_MODULES) Makefile $(if $(wildcard build/xa_compiler_selftest_all.aln/.),force-selftest-dir-guard) | build
	@set -eu; [ ! -d "$@" ] || { echo "error: $@ is a directory" >&2; exit 1; }; \
	tmp=$$(mktemp build/.xa_compiler_selftest_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in build/xa_compiler_all.aln $(COMPILER_SELFTEST_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	[ ! -d "$@" ] && mv -f -- "$$tmp" "$@" || { echo "error: $@ is a directory" >&2; exit 1; }

ifdef DARWIN_HOST
.PHONY: build/alien-compiler-selftest
build/alien-compiler-selftest:
	@echo "build/alien-compiler-selftest is Linux-only (macOS dispatches selftests via tests/multi_target/platforms/apple/darwin_portable_test.aln)" >&2; exit 1
else
build/alien-compiler-selftest: build/xa_compiler_selftest_all.aln $(compiler-prereq) $(if $(wildcard build/alien-compiler-selftest/.),force-selftest-dir-guard) | build
	@[ ! -d "$@" ] || { echo "error: $@ is a directory" >&2; exit 1; }
	@$(call cached-tool,xa-compile-air-m4b-elf-packed,"$<",$(call build-native-tool,xa-compile-air-m4b-elf-packed))
endif

# Build the native Alien tools (ordered LPT for optimal `make -j` scheduling).
tools: build/alien-test build/alien build/alien-tv build/alien-lean build/alien-air-eval build/alien-verify build/alien-eval build/alien-render build/alien-link build/alien-opt build/alien-fmt build/alien-ir-verify build/alien-fuzz build/alien-run build/alien-runner build/alien-mvc build/alien-pkg build/alien-surface

build/xa_cli_all.aln: $(CLI_MODULES) Makefile | build
	@set -eu; tmp=$$(mktemp build/.xa_cli_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in $(CLI_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

build/alien: build/xa_cli_all.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

# Assemble one compilation unit for both the Linux ELF and Darwin Mach-O tool recipes.
build/xa_xao_linker_all.aln: $(XAO_LINKER_MODULES) Makefile | build
	@set -eu; tmp=$$(mktemp build/.xa_xao_linker_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in $(XAO_LINKER_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

build/alien-link: build/xa_xao_linker_all.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

# EVAL_MODULES preserves source order so macros precede their uses, including xae-def-b* in xa_eval_word.aln.
# Keep tests/multi_target/platforms/apple/macos_host_test.aln's Make-free assembly in the same order. The gitignored
# build/xa_eval_all.aln is the first prerequisite so the tool cache key covers all shards.
build/xa_eval_all.aln: $(EVAL_MODULES) Makefile | build
	@set -eu; tmp=$$(mktemp build/.xa_eval_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in $(EVAL_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

build/alien-eval: build/xa_eval_all.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-eval)

# alien-air-eval is split across tools/air_eval/*.aln shards plus the tools/xa_air_eval.aln driver (last: every macro
# a shard uses is defined above it). They are concatenated in AIR_EVAL_MODULES order, with one newline between shards,
# into the gitignored build/xa_air_eval_all.aln, which is the first prerequisite so the tool cache key covers all shards.
build/xa_air_eval_all.aln: $(AIR_EVAL_MODULES) Makefile | build
	@set -eu; tmp=$$(mktemp build/.xa_air_eval_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in $(AIR_EVAL_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

build/alien-air-eval: build/xa_air_eval_all.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/xa_opt_all.aln: $(OPT_MODULES) Makefile | build
	@set -eu; tmp=$$(mktemp build/.xa_opt_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in $(OPT_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

build/alien-opt: build/xa_opt_all.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/xa_self_test_all.aln: $(SELF_TEST_MODULES) Makefile | build
	@set -eu; tmp=$$(mktemp build/.xa_self_test_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in $(SELF_TEST_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

build/alien-test: build/xa_self_test_all.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/xa_lean_all.aln: $(LEAN_MODULES) Makefile | build
	@set -eu; tmp=$$(mktemp build/.xa_lean_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in $(LEAN_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

build/alien-lean: build/xa_lean_all.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/xa_verify_all.aln: $(VERIFY_MODULES) Makefile | build
	@set -eu; tmp=$$(mktemp build/.xa_verify_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in $(VERIFY_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

build/alien-verify: build/xa_verify_all.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

# alien-render is split across lib/surface/*.aln (pure Alien-H printer), tools/render/*.aln shards, and the
# tools/xa_render.aln driver (last: every macro a shard uses is already defined above it). They are concatenated
# with newline separators into the gitignored build/xa_render_all.aln single compilation unit.
build/xa_render_all.aln: $(RENDER_SURFACE_MODULES) $(RENDER_MODULES) Makefile | build
	@set -eu; tmp=$$(mktemp build/.xa_render_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in $(RENDER_SURFACE_MODULES) $(RENDER_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

build/alien-render: build/xa_render_all.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

# alien-fuzz is split across tools/fuzz/*.aln shards plus the tools/xa_fuzz.aln driver. They are concatenated in
# FUZZ_MODULES order, with one newline between shards, into the gitignored build/xa_fuzz_all.aln.
build/xa_fuzz_all.aln: $(FUZZ_MODULES) Makefile | build
	@set -eu; tmp=$$(mktemp build/.xa_fuzz_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in $(FUZZ_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

build/alien-fuzz: build/xa_fuzz_all.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/xa_ir_verify_all.aln: $(IR_VERIFY_MODULES) Makefile | build
	@set -eu; tmp=$$(mktemp build/.xa_ir_verify_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in $(IR_VERIFY_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

build/alien-ir-verify: build/xa_ir_verify_all.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

# alien-fmt is split across tools/fmt/*.aln shards plus the tools/xa_fmt.aln driver (last: every macro a shard uses is
# defined above it). They are concatenated in FMT_MODULES order, with one newline between shards, into the gitignored
# build/xa_fmt_all.aln, which is the first prerequisite so the tool cache key covers all shards.
build/xa_fmt_all.aln: $(FMT_MODULES) Makefile | build
	@set -eu; tmp=$$(mktemp build/.xa_fmt_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in $(FMT_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

build/alien-fmt: build/xa_fmt_all.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

# alien-run is split across tools/run/*.aln shards plus the tools/xa_run.aln driver (last: every macro a shard uses is
# defined above it). They are concatenated in RUN_MODULES order, with one newline between shards, into the gitignored
# build/xa_run_all.aln, which is the first prerequisite so the tool cache key covers all shards.
build/xa_run_all.aln: $(RUN_MODULES) Makefile | build
	@set -eu; tmp=$$(mktemp build/.xa_run_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in $(RUN_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

build/alien-run: build/xa_run_all.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

# The CLI resolves the sibling manifest import for both native and direct script runs.
RUNNER_SRCS := tools/xa_run_tests.aln lib/devtools/mod_path.aln tools/xa_run_tests_lib.aln tools/runner/stage0_map.aln tools/xa_run_tests_suites.aln \
	lib/str.aln lib/cli.aln lib/sh.aln lib/testkit.aln
build/alien-runner: $(RUNNER_SRCS) build/alien $(compiler-prereq) | build
	@$(call cached-tool,alien-runner,$(RUNNER_SRCS) build/alien,\
		CC="$(if $(DARWIN_HOST),$(DARWIN_CC),$(CC))" build/alien --lib-dir lib --compiler "$(COMPILER)" --file tools/xa_run_tests.aln --bin "$$staging/tool")

# Use the normal import resolver and include the CLI's transitive library inputs in the cache key.
MVC_CLI_SRCS := tools/mvc/alien_mvc.aln lib/devtools/mod_path.aln lib/result.aln lib/sh.aln lib/str.aln \
	lib/mvc/schema.aln lib/mvc/core.aln lib/mvc/changeset.aln lib/db/types.aln \
	lib/json.aln lib/json_scan.aln lib/regex_mods/regex.aln lib/regex_mods/regex_syntax.aln lib/regex_mods/regex_dfa.aln \
	lib/touch/fe_builtins.aln lib/touch/fe_sexpr.aln lib/touch/runtime_mods/codec.aln lib/touch/proto_ids.aln \
	lib/common_util.aln lib/macros.aln lib/db/rowpack.aln lib/mvc/rowpack.aln
build/alien-mvc: $(MVC_CLI_SRCS) build/alien $(compiler-prereq) Makefile | build
	@$(call cached-tool,alien-mvc,$(MVC_CLI_SRCS) build/alien Makefile,\
		CC="$(if $(DARWIN_HOST),$(DARWIN_CC),$(CC))" build/alien --lib-dir lib --compiler "$(COMPILER)" -O2 --file "$<" --bin "$$staging/tool")

# Native compiled AlienOS boot/package release tool (promoted from tools/scripts/alien-pkg.aln).
PKG_CLI_SRCS := tools/scripts/alien-pkg.aln tools/scripts/alien_pkg_m5.aln lib/str.aln lib/sh.aln lib/result.aln lib/ct.aln \
	lib/argon2.aln lib/crypto.aln lib/crypto_safe.aln lib/crypto_aes_ct.aln lib/crypto_hash.aln \
	lib/crypto_field25519.aln lib/crypto_scalar25519.aln lib/crypto_sha3.aln lib/crypto_ecc_vm.aln \
	lib/crypto_hpke.aln lib/crypto_mldsa.aln lib/crypto_mldsa_ntt.aln lib/crypto_mlkem.aln lib/crypto_mlkem_ntt.aln \
	lib/secret_mods/secret_slots.aln lib/os/sys.aln lib/os/access.aln lib/os/access_profiles.aln lib/os/access_cert.aln \
	lib/os/boot_mods/boot_access.aln lib/os/boot_mods/boot_sm.aln lib/os/boot_mods/boot_m5_sm.aln lib/os/boot_mods/boot_codec.aln lib/os/boot_mods/boot_blob.aln \
	lib/os/boot_mods/boot_sig.aln lib/os/boot_mods/boot_kdf.aln lib/os/boot_mods/boot_ctl.aln lib/os/boot_mods/boot_policy.aln lib/os/boot_mods/boot_policy_wire.aln \
	lib/os/keystore_mods/keystore_be.aln lib/os/keystore.aln lib/os/keystore_mods/keystore_user.aln lib/os/pkg_install.aln lib/os/boot_mods/boot_ops_v2.aln \
	lib/algorithms_mods/base64.aln lib/algorithms_mods/base64_ct.aln
build/alien-pkg: $(PKG_CLI_SRCS) build/alien $(compiler-prereq) Makefile | build
	@$(call cached-tool,alien-pkg,$(PKG_CLI_SRCS) build/alien Makefile,\
		CC="$(if $(DARWIN_HOST),$(DARWIN_CC),$(CC))" build/alien --shake --lib-dir lib --compiler "$(COMPILER)" -O2 --file "$<" --bin "$$staging/tool")

# Native compiled Translation Validation (`--verify-compile`) driver tool.
TV_CLI_SRCS := tools/tv/alien_tv_driver.aln lib/devtools/mod_path.aln tools/tv/tv_snap_conv.aln tools/tv/tv_native_bind.aln \
	tools/tv/tv_elf_obj_bind.aln tools/tv/tv_elf_obj_arch.aln tools/tv/tv_elf_obj_abi.aln tools/tv/tv_elf_obj_a64_abi.aln tools/tv/tv_wasm_validate.aln \
	tools/tv/tv_witness_s1.aln tools/tv/tv_witness_s2.aln tools/tv/tv_witness_s3.aln \
	lib/str.aln lib/sh.aln lib/result.aln lib/crypto.aln lib/crypto_hash.aln \
	lib/crypto_field25519.aln lib/crypto_scalar25519.aln lib/crypto_ecc_vm.aln
build/alien-tv: $(TV_CLI_SRCS) build/alien $(compiler-prereq) Makefile | build
	@$(call cached-tool,alien-tv,$(TV_CLI_SRCS) build/alien Makefile,\
		CC="$(if $(DARWIN_HOST),$(DARWIN_CC),$(CC))" build/alien --no-macro-cache --lib-dir lib --compiler "$(COMPILER)" --file "$<" --bin "$$staging/tool")

# Native compiled Alien Surface Syntax (.alh <-> .aln) transpiler CLI.
SURFACE_SRCS := tools/xa_surface.aln $(filter-out lib/surface/alien_h.aln,$(RENDER_SURFACE_MODULES)) \
	lib/str.aln lib/sh.aln lib/fs_safe.aln lib/path.aln lib/result.aln lib/crypto_hash.aln
build/alien-surface: $(SURFACE_SRCS) build/alien $(compiler-prereq) Makefile | build
	@$(call cached-tool,alien-surface,$(SURFACE_SRCS) build/alien Makefile,\
		CC="$(if $(DARWIN_HOST),$(DARWIN_CC),$(CC))" build/alien --lib-dir lib --compiler "$(COMPILER)" -O2 --file "$<" --bin "$$staging/tool")

# Keep the generation rule available to native and cold bootstrap builds.
# An explicit assembly request (or a stray directory at $@) also forces the recipe.
.PHONY: force-assemble
force-assemble:
ifneq ($(filter assemble,$(MAKECMDGOALS)),)
build/xa_compiler_all.aln: force-assemble
endif
build/xa_compiler_all.aln: $(COMPILER_MODULES) Makefile $(if $(wildcard build/xa_compiler_all.aln/.),force-assemble) | build
	@set -eu; [ ! -d "$@" ] || { echo "error: $@ is a directory" >&2; exit 1; }; \
	tmp=$$(mktemp build/.xa_compiler_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in $(COMPILER_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	[ ! -d "$@" ] || { echo "error: $@ is a directory" >&2; exit 1; }; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

assemble: build/xa_compiler_all.aln

# Regenerate (or --check) the x86-64 runtime template shards in src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl_*.aln with the LIVE backend
# (tests/run_air_m4b_gen_templates.aln: strict BEGIN/END markers per shard, everything outside the regions kept, and
# only the shards whose bytes changed rewritten). Run it after any change to the portable runtime, the AIR pipeline or
# the x86-64 backend; tests/run_air_m4b_selftest.aln fails while stale.
# air-m4b-templates / air-m4b-templates-check are aliases. A regeneration is also published to the shared derived
# cache, keyed by the Makefile, the compiler, build/alien, build/alien-run, the generator sources, every compiler module
# that is not a shard, and each shard's hand-written text outside its BEGIN/END GENERATED region (the generator rebuilds
# every region, so a stale or other-branch region still hits). The same regeneration in another worktree or after a
# branch switch is then installed in milliseconds. A shard without exactly one ordered marker pair bypasses the cache
# (fail closed: a partial key could restore stale shards over hand-written edits). The shards are cached and installed
# as one all-or-nothing set; NO_CACHE=1 always re-runs the generator and templates-check never consults the cache.
.PHONY: templates templates-check air-m4b-templates air-m4b-templates-check
templates: assemble | build/alien-run
	@set -eu; $(DERIVED_SH); dtmp=""; s1=""; s2=""; stage=""; \
	trap '[ -z "$$dtmp" ] || rm -f -- "$$dtmp"; [ -z "$$s1" ] || rm -f -- "$$s1"; [ -z "$$s2" ] || rm -f -- "$$s2"; [ -z "$$stage" ] || rm -rf -- "$$stage"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	cdir=$$(derived_dir templates); key=""; hit=0; keysrc=""; shard_key=""; \
	tmpl_markers_ok() { for m in $(TMPL_SHARDS); do \
		name=$${m#src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl_}; name=$${name%.aln}; \
		awk -v b=";; BEGIN GENERATED AIR-M4B RUNTIME $$name" -v e=";; END GENERATED AIR-M4B RUNTIME $$name" \
		    '$$0 == b { nb++; lb = NR } $$0 == e { ne++; le = NR } END { exit !(nb == 1 && ne == 1 && lb < le) }' "$$m" 2>/dev/null || { \
			echo "[CACHE] $$m is unreadable or lacks exactly one ordered BEGIN/END GENERATED marker pair; bypassing the shared derived cache" >&2; \
			return 1; }; \
	done; }; \
	if [ -n "$$cdir" ] && [ -x "$(COMPILER)" ] && [ -x build/alien ] && [ -x build/alien-run ] && tmpl_markers_ok && \
	   keysrc=$$(_hash_files Makefile "$(COMPILER)" build/alien build/alien-run $(TMPL_GEN_SRCS) $(TMPL_NON_SHARD_MODULES) 2>/dev/null) && \
	   shard_key=$$(for m in $(TMPL_SHARDS); do \
	       name=$${m#src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl_}; name=$${name%.aln}; \
	       awk -v b=";; BEGIN GENERATED AIR-M4B RUNTIME $$name" -v e=";; END GENERATED AIR-M4B RUNTIME $$name" \
	           '$$0 == b { inside = 1; print; next } $$0 == e { inside = 0; print; next } !inside { print }' "$$m"; \
	       printf '\0%s\0\n' "$$m"; \
	   done | _sha256) && key=$$(printf 'templates-v5\n%s\n%s\n' "$$keysrc" "$$shard_key" | _sha256); then \
		stage=$$(mktemp -d src/.tmplstage.XXXXXX); \
		hit=1; \
		for m in $(TMPL_SHARDS); do \
			b=$${m##*/}; \
			derived_fetch "$$cdir/$$key.$$b" "$$stage/$$b" "$$stage/.tmp.XXXXXX" || { hit=0; break; }; \
		done; \
		if [ "$$hit" = 1 ]; then \
			for m in $(TMPL_SHARDS); do \
				b=$${m##*/}; \
				if ! cmp -s "$$stage/$$b" "$$m"; then mv -f -- "$$stage/$$b" "$$m"; fi; \
			done; \
			echo "[CACHE HIT] $(words $(TMPL_SHARDS)) x86-64 template shards from $$cdir (restored from the shared derived cache; use NO_CACHE=1 to re-run the generator)"; \
		fi; \
		rm -rf -- "$$stage"; stage=""; \
	fi; \
	if [ "$$hit" = 0 ]; then \
		$(SCRIPT_CACHE_SH); \
		PATH="$(TOOL_PATH)" COMPILER="$(COMPILER)" ./tests/run_air_m4b_gen_templates.aln; \
		if [ -n "$$key" ]; then \
			for m in $(TMPL_SHARDS); do b=$${m##*/}; derived_store "$$m" "$$cdir/$$key.$$b" || true; done; \
			derived_trim "$$cdir" 28; \
		fi; \
	fi
	@$(MAKE) assemble

templates-check: assemble | build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" COMPILER="$(COMPILER)" ./tests/run_air_m4b_gen_templates.aln --check

air-m4b-templates: templates

air-m4b-templates-check: templates-check

# Dependency preflight: compiled programs and the compiler need only the Linux kernel; the dev tooling (XAO cache, test
# runner) also assumes a POSIX sh + coreutils/findutils (sh, find, stat, mkdir, touch, mktemp, timeout, sha256sum, realpath,
# id, getent, cat/grep/sed/awk/sort). Exceptions: cold bootstrap needs cc; make verify needs lean (zero python3). as/ld/objdump,
# python3, node, gcc, rustc/cargo, lean and make are OPTIONAL; checks needing a missing tool print
# "[SKIP] <check>: <tool> not found" (never PASS). `make` itself is optional too: on hosts
# without it run `build/alien-runner [-j N] [deps|test|examples|verify|all|fuzz]` (zero-libc native Alien).
deps: build/alien-runner
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-runner deps

# Run the full verification suite + proof-carrying E-Graph, renderer, fuzzer & Lean 4 self-test
# (the Lean self-test always runs; its live-kernel checks print [SKIP] when lean is missing)
# deps preflight runs inside alien-runner after `all` (no `make -j` race between deps and all)
test: all $(SELFTEST_COMPILER_DEP)
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/gen-w7-vectors.aln --check
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" CC="$(CC)" MAKE="$(MAKE)" build/alien-runner test

# Fast, offline-safe cross-pillar suite for `--network=none` containers (typical warm-build target at QUICK_TEST_JOBS=4: ~2-3 min, ~1.5 GiB peak RSS).
# CI runs the AlienDB suites once, in `make test-db`, so it calls test-quick-without-db. That is a target and no setting, because make also
# takes settings from the environment and from a make around it, and then a plain `make test-quick` would leave them out and be green. For
# the same reason the number of jobs must be a plain integer, not `4 --skip-db-suite`.
QUICK_TEST_JOBS ?= 4
QUICK_JOB_VALUES := 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16
QUICK_JOBS_GUARD = $(if $(filter-out 1,$(words $(QUICK_TEST_JOBS)))$(filter-out $(QUICK_JOB_VALUES),$(QUICK_TEST_JOBS)),$(error QUICK_TEST_JOBS must be one integer in 1..16))
test-quick: build/alien-compiler $(SELFTEST_COMPILER_DEP) tools
	$(QUICK_JOBS_GUARD)
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir bench/u64 --lib-dir tests/u64 tests/u64/oracle_check_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/run_quick_tests.aln --jobs $(QUICK_TEST_JOBS)

test-quick-without-db: build/alien-compiler $(SELFTEST_COMPILER_DEP) tools
	$(QUICK_JOBS_GUARD)
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir bench/u64 --lib-dir tests/u64 tests/u64/oracle_check_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/run_quick_tests.aln --jobs $(QUICK_TEST_JOBS) --skip-db-suite

# Opt-in multi-target smoke gate. Each script reports missing optional host tools as SKIP.
ifdef DARWIN_HOST
# On a macOS Apple Silicon host: independent suites, including Apple Phase 2B with --no-skip against the real SDK
# (SDKROOT defaults to `xcrun --show-sdk-path`), then the serial native host and Wasm checks.
test-mt: build/alien-compiler build/alien build/alien-run build/alien-link build/alien-test build/alien-ir-verify build/alien-air-eval build/xa_eval_all.aln
# Independent suites, one per processor at a time (MT_JOBS=N overrides). Every one runs even if another fails.
# Start with win64 LSP, Phase 2B and xcframework. acr_lib_mobile_test comes last: alone it needs more than a third of its
# limit, and by then the long suites are done or nearly done. run-mt-ci.aln refuses an empty or nonnumeric job count.
	@set -eu; $(SCRIPT_CACHE_SH); if [ -z "$${SDKROOT:-}" ]; then SDKROOT=$$(xcrun --show-sdk-path 2>/dev/null || true); export SDKROOT; fi; \
	jobs="$(MT_JOBS)"; [ -n "$$jobs" ] || jobs=$$(getconf _NPROCESSORS_ONLN) || jobs=; \
	case "$$jobs" in ''|*[!0-9]*) ;; *) if [ "$$jobs" -gt 16 ] 2>/dev/null; then jobs=16; fi;; esac; \
	PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/run-mt-ci.aln -- --jobs "$$jobs" --verbose -- \
		300s tests/multi_target/toolchain/win64_test_lsp_doc_parity_test.aln \
		600s tests/multi_target/platforms/apple/phase2b_apple_test.aln --no-skip \
		600s tests/multi_target/platforms/apple/xcframework_test.aln \
		120s tests/multi_target/platforms/apple/p10_mt_apple_android_ml_test.aln \
		120s tests/multi_target/platforms/android/p9_mt_a64_android_test.aln \
		120s tests/multi_target/wasm32/embedded_maturity_security_test.aln \
		120s tests/multi_target/platforms/p11_mt_gpu_fp16_wasm_test.aln \
		120s tests/multi_target/wasm32/wasm32_leaf_size_test.aln \
		120s tests/multi_target/wasm32/wasm32_wave4uc_opt_test.aln \
		120s tests/multi_target/wasm32/wasm32_leaf_body_test.aln \
		120s tests/multi_target/wasm32/wasm32_simd_loop_speed_test.aln \
		120s tests/multi_target/wasm32/wasm32_const_ptr_table_test.aln \
		120s tests/multi_target/wasm32/wasm32_wave4ub_opt_test.aln \
		120s tests/multi_target/wasm32/wasm_embedded_example_test.aln \
		120s tests/multi_target/wasm32/wasm32_unwind_protect_mv_gc_test.aln \
		120s tests/multi_target/optimizer/w4rd_x64_opt_parity_test.aln \
		120s tests/multi_target/optimizer/w4re_x64_opt_parity_test.aln \
		120s tests/multi_target/optimizer/w4rf_x64_opt_parity_test.aln \
		120s tests/multi_target/optimizer/w4ud_wasm_opt_parity_test.aln \
		120s tests/multi_target/lib_objects/acr_lib_mobile_test.aln
# These run alone: the first uses several processors itself and needs more than half of its limit, and the second can
# measure time (ALIEN_WASM_BASELINE).
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" $(TIMEOUT_120) build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/apple/macos_host_test.aln --no-skip
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" $(TIMEOUT_120) build/alien-run --lib-dir lib tests/multi_target/wasm32/p12_wasm32_opt_w2_test.aln
	@printf '[N/A] freestanding_lib_and_air_opt_test.aln: Linux-only (requires build/alien-compiler-selftest and x86-64 ELF host)\n'

# Shell helpers that run independent checks ("lanes") at the same time, for POSIX sh and the bash 3.2 of macOS. The macOS CI
# job gets the same text from `make lanes-sh`.
#  lanes_open: make the private directory $lanes. When the shell exits for any reason, a signal included, every lane still
#     running is stopped, its partial log is printed and $lanes is removed.
#  lanes_cancel: what a signal runs. It ignores further signals first, because make passes on its own and a second one would
#     end the cleanup half way.
#  lanes_hold, lanes_go: a signal between the two ends the shell at lanes_go. Start and note a lane between them, or a
#     signal in that gap would lose it.
#  lane NAME PID: note the background job PID, started under `set -m` so that it leads a process group. Its output goes to
#     $lanes/NAME.log. A lane without that file writes straight to the terminal.
#  lanes_jobs, lanes_lead: make the next job lead a process group. dash turns `set -m` off when it has no terminal, as in
#     CI, and lanes_jobs fails. Then setsid starts the job. It keeps the process id, because the child of a shell without
#     job control leads no group yet.
#  lanes_start NAME COMMAND...: start COMMAND as a lane with $lanes/NAME as its TMPDIR.
#  lanes_wait: print each log as soon as its lane ends, so that a lane that hangs holds back only its own. Sets lanes_rc=1
#     if any lane exits nonzero.
#  lanes_kill PID...: stop these lanes: TERM, then KILL after LANES_GRACE seconds (default 2; a cancelled GitHub job has
#     about 7 s before its own TERM). lanes_wait does this for what a lane leaves behind. It reaches the child processes,
#     the process groups of the lanes and those seen below them, but not a process that moved to its own session after
#     its parent ended. Without a process list, only the groups of the lanes.
define LANES_SH
lanes_cancel() { trap '' HUP INT TERM; exit 1; }; \
lanes_open() { lanes=; lanes_live=; lanes_rc=0; trap 'lanes_stop' EXIT; trap 'lanes_cancel' HUP INT TERM; \
	lanes=$$(mktemp -d "$${TMPDIR:-/tmp}/ln.XXXXXX"); }; \
lanes_hold() { lanes_sig=; trap 'lanes_sig=1' HUP INT TERM; }; \
lanes_go() { trap 'lanes_cancel' HUP INT TERM; [ -z "$$lanes_sig" ] || lanes_cancel; }; \
lane() { lanes_live="$$lanes_live $$1:$$2"; }; \
lanes_jobs() { set -m 2>/dev/null; case $$- in *m*) return 0;; *) return 1;; esac; }; \
lanes_lead() { if lanes_jobs; then _j=; else _j=$$(command -v setsid || :); fi; }; \
lanes_start() { _n=$$1; shift; mkdir -- "$$lanes/$$_n"; lanes_hold; lanes_lead; \
	TMPDIR="$$lanes/$$_n" $$_j "$$@" > "$$lanes/$$_n.log" 2>&1 & lane "$$_n" "$$!"; set +m; lanes_go; }; \
lanes_print() { \
	if [ -n "$${GITHUB_ACTIONS:-}" ]; then echo "::group::$$1 ($$2)"; else echo "=== $$1 ($$2) ==="; fi; \
	if [ -f "$$lanes/$$1.log" ]; then cat -- "$$lanes/$$1.log"; [ -z "$$(tail -c 1 "$$lanes/$$1.log")" ] || echo; fi; \
	[ -z "$${GITHUB_ACTIONS:-}" ] || echo "::endgroup::"; }; \
lanes_busy() { case " $$(ps -o ppid= -o stat= -p "$$1" 2>/dev/null) " in \
	*" $$$$ "*Z*) return 1;; *" $$$$ "*) return 0;; "  ") kill -0 "$$1" 2>/dev/null;; *) return 1;; esac; }; \
lanes_wait() { while [ -n "$$lanes_live" ]; do for _l in $$lanes_live; do _p=$${_l##*:}; _s=0; \
	! lanes_busy "$$_p" || continue; \
	wait "$$_p" || _s=$$?; lanes_kill "$$_p"; \
	lanes_hold; _left=; for _m in $$lanes_live; do [ "$$_m" = "$$_l" ] || _left="$$_left $$_m"; done; lanes_live=$$_left; \
	lanes_print "$${_l%:*}" "exit $$_s"; [ "$$_s" = 0 ] || { echo "FAIL: lane $${_l%:*} exited $$_s" >&2; lanes_rc=1; }; lanes_go; \
	done; [ -z "$$lanes_live" ] || sleep 1; done; }; \
lanes_scan() { _t=$$(ps -A -o pid= -o ppid= -o pgid= -o stat=) && [ -n "$$_t" ] || return 1; \
	_o=$$(printf '%s\n' "$$_t" | awk -v seen="$$lanes_seen" -v self="$$$$" ' \
	BEGIN { n = split(seen, a, " "); for (i = 1; i <= n; i++) g[a[i]] = 1 } \
	{ p[NR] = $$1; q[NR] = $$2; r[NR] = $$3; z[NR] = $$4; if ($$1 == self) mine = $$3 } \
	END { do { c = 0; for (i = 1; i <= NR; i++) if (!(p[i] in k) && p[i] != self \
		&& ((q[i] == self && (p[i] in g)) || (q[i] in k) || (r[i] != mine && (r[i] in g)))) { k[p[i]] = 1; c = 1; if (r[i] != mine) g[r[i]] = 1 } } while (c); \
		for (i = 1; i <= NR; i++) if ((p[i] in k) && z[i] !~ /^Z/) printf "%s ", p[i]; \
		printf "|"; for (i in g) printf "%s ", i }') || return 1; lanes_pids=$${_o%%|*}; lanes_seen=$${_o#*|}; }; \
lanes_kill() { lanes_seen=$$*; _i=0; while [ "$$_i" -lt $$(($${LANES_GRACE:-2} * 2 + 4)) ]; do \
	lanes_scan || { lanes_pids=; for _g in $$lanes_seen; do lanes_pids="$$lanes_pids -$$_g"; done; }; \
	[ -n "$$lanes_pids" ] || break; _g=KILL; [ "$$_i" -ge $$(($${LANES_GRACE:-2} * 2)) ] || _g=TERM; \
	kill -s "$$_g" -- $$lanes_pids 2>/dev/null || :; sleep 0.5; _i=$$((_i + 1)); done; }; \
lanes_stop() { trap '' HUP INT TERM; trap - EXIT; _q=; for _l in $$lanes_live; do _q="$$_q $${_l##*:}"; done; \
	[ -z "$$_q" ] || lanes_kill $$_q; \
	for _l in $$lanes_live; do lanes_print "$${_l%:*}" "stopped, log so far"; done; [ -z "$$lanes" ] || rm -rf -- "$$lanes"; }
endef

.PHONY: lanes-sh
lanes-sh:
	@printf '%s\n' $(call sh-quote,$(LANES_SH))

# Cold bootstrap includes an uncached byte-for-byte Mach-O fixed-point proof (see compiler-stages), so the full alien-test
# run (which includes Phase 0) passes --skip-bootstrap.
# Four checks run at the same time. Phase 1 compiles the whole compiler with its self-tests: it starts with a long
# single-core part that needs little memory, and the other three checks are short and small, so they fit beside it.
# Phases 6 and 17 wait on actor timers, so they run alone at the end. The second check gets every other phase of the
# list that alien-test itself runs: --skip-phases refuses a phase that is named twice or does not exist. Each check has
# its own TMPDIR (short, for socket paths). A check that exits nonzero fails the target after all of them ran.
DARWIN_HEAVY_PHASES := 1
DARWIN_TIMED_PHASES := 6,17
.PHONY: test-darwin-full
test-darwin-full:
	@for t in "$(CC)" "$(DARWIN_CC)" cmp shasum; do \
		command -v "$$t" >/dev/null || { echo "test-darwin-full: $$t not found" >&2; exit 1; }; done
	$(MAKE) bootstrap
	$(MAKE) render-src
	$(MAKE) templates-check
	@set -eu; $(SCRIPT_CACHE_SH); $(LANES_SH); PATH="$(TOOL_PATH)"; export PATH; lanes_open; \
	lanes_start heavy build/alien-test --skip-bootstrap --phases $(DARWIN_HEAVY_PHASES); \
	lanes_start rest build/alien-test --skip-bootstrap --skip-phases $(DARWIN_HEAVY_PHASES),$(DARWIN_TIMED_PHASES); \
	lanes_start p10 $(TIMEOUT_120) build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/apple/p10_mt_apple_android_ml_test.aln; \
	lanes_start p11 $(TIMEOUT_120) build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/p11_mt_gpu_fp16_wasm_test.aln; \
	lanes_wait; \
	lanes_start timed build/alien-test --skip-bootstrap --phases $(DARWIN_TIMED_PHASES); \
	lanes_wait; exit "$$lanes_rc"
else
test-mt: build/alien-compiler $(SELFTEST_COMPILER_DEP) build/alien build/alien-run build/alien-fmt build/alien-pkg build/alien-eval build/alien-ir-verify build/alien-lean build/xa_compiler_all.aln build/xa_fmt_all.aln \
		build/alien-verify build/alien-render build/alien-link build/alien-air-eval build/alien-test build/xa_xao_linker_all.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib tests/compiler/caps/cap_unknown_bit_failclosed_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" $(TIMEOUT_120) build/alien-run --lib-dir lib tests/multi_target/alien_s/als_neon_bf16_simd_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" $(TIMEOUT_120) build/alien-run --lib-dir lib tests/multi_target/alien_s/als_neon_v2_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" $(subst 120,600,$(TIMEOUT_120)) build/alien-run --lib-dir lib tests/multi_target/alien_s/als_v128_ml_ops_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" $(subst 120,300,$(TIMEOUT_120)) build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/toolchain/win64_test_lsp_doc_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib tests/multi_target/toolchain/win64_cache_pkg_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/toolchain/run_cache_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib tools/scripts/mt-swarm.aln selftest
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib tests/multi_target/mt_fuzz_oracle.aln --seed 42 --iters 2
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/win64_diff/win64_diff_driver_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/win64_diff/win64_diff_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_simd_spill_r16_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_intrinsics_atomics_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_wide_simd_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_stock_live_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/win64_parity/win64_pal_threads_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_ffi_dll_interop_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_abi_calling_conv_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_fs_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target "tests/multi_target/platforms/win64_data_formats_crlf_test.aln"
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_large_buf_mem_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_web_net_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_rpc_obs_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_ml_cpu_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_search_time_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/win64_parity/win64_peg_query_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/win64_parity/win64_markup_text_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/win64_parity/win64_graph_layout_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_acr_otp_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/p4_win64_quotes_dwarf_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_gc_exc_stack_stress_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_unwind_live_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_native_host_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/toolchain/win64_diag_crlf_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_host_builder_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_console_argv_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64/win64_acr_sh_getenv_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 900 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/toolchain/win64_host_tools_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 900 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_cli_flags_errors_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/win64_stdlib_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib tests/multi_target/ffi/ffi_polish_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/ffi/gc_reentry_roots_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/ffi/export_c_jit_bool_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/ffi/standalone_tc_bounds_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/ffi/ffi_zerocopy_buf_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/ffi/ffi_crc32c_update_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/runtime/rt_buf_simd_fastpath_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/runtime/rt_str_bytes_simd_p5_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/runtime/rt_p6_simd_fastpath_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/runtime/rt_p7_simd_fastpath_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/runtime/rt_p8_simd_fastpath_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/runtime/rt_p9_simd_fastpath_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/ffi/exportc_strict_sentinel_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/lib_objects/lib_cpu_features_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/lib_objects/lib_t0_gs_fastpath_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/leaf_cabi/tier0_cabi_fast_entry_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/leaf_cabi/leaf_switch_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/leaf_cabi/leaf_iv_a64_spill_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/leaf_cabi/leaf_large_cap_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/leaf_cabi/leaf_cross_target_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/leaf_cabi/leaf_stack15_promo_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/leaf_cabi/leaf_swar_u64_norm_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/lib_objects/obj_quoted_bignum_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/lib_objects/lib_shared_rt_throw_gc_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/lib_objects/acr_lib_throw_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/lib_objects/c_main_env_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib tests/multi_target/wasm32/mobile_wasm_audit_pins_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/aarch64/p8_a64_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/codegen/cross_target_backend_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/codegen/cross_target_parity_w2_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/optimizer/r16_loop_pwf_bce_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/optimizer/r16_slp_multistore_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/toolchain/irv_file_imports_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib tests/ir_verify/irv_regress_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/android/p9_mt_a64_android_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/aarch64/p9_a64_opt_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/aarch64/p10_a64_codegen_w2_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/aarch64/a64_cli_tramp_compact_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/aarch64/a64_w2a_bugfix_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/apple/p10_mt_apple_android_ml_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/platforms/p11_mt_gpu_fp16_wasm_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib tests/multi_target/wasm32/p12_wasm32_opt_w2_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/wasm32/wasm32_leaf_size_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/wasm32/wasm32_wave4ub_opt_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/wasm32/wasm32_wave4uc_opt_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/wasm32/wasm32_leaf_body_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/wasm32/wasm32_simd_loop_speed_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/wasm32/wasm32_const_ptr_table_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib tests/multi_target/wasm32/wasm_embedded_example_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/wasm32/wasm32_strip_embedded_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib tests/multi_target/wasm32/embedded_maturity_security_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib tests/multi_target/wasm32/wasm32_unwind_protect_mv_gc_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib tests/multi_target/embedded_bench_wasm_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/freestanding/freestanding_lib_and_air_opt_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/freestanding/alien_s_wave_a_macho_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/lib_objects/hidden_visibility_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/freestanding/alien_s_u32_atomics_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib tests/multi_target/freestanding/alien_s_s3_atomics_c11_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib tests/multi_target/freestanding/alien_s_win64_coff_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib tests/multi_target/freestanding/alien_s_wasm32_addr_guard_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib tests/multi_target/freestanding/alien_s_s3_ergonomics_size_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib tests/multi_target/freestanding/alien_s_native_abi_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/lib_objects/acr_lib_mobile_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/optimizer/opt_h2l_f64_result_f64vec_sroa_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/optimizer/oss_cpp_headroom_opt_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/optimizer/w4rd_x64_opt_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/optimizer/w4re_x64_opt_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/optimizer/w4rf_x64_opt_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/optimizer/w4ud_wasm_opt_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/runtime/par_pool_nursery_perf_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/runtime/par_pool_handoff_unwind_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/runtime/par_pool_l1_nested_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/runtime/posix_fd_dir_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib tests/multi_target/toolchain/compiler_concat_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 300 build/alien-run --lib-dir lib tests/multi_target/lib_objects/lib_otel_throw_unwind_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 180 build/alien-run --lib-dir lib tests/multi_target/lib_objects/elf_rt_deadshake_r1_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 600 build/alien-run --lib-dir lib tests/multi_target/toolchain/dense_airl_parity_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" $(TIMEOUT_120) build/alien-run --lib-dir lib --lib-dir tests/multi_target tests/multi_target/alien_s/als_s3_1b_interop_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" $(TIMEOUT_120) build/alien-run --lib-dir lib tests/multi_target/alien_s/als_leaf_visibility_test.aln
endif

# Optional Alien-ML runtime. Vulkan is loaded at run time; no Vulkan SDK or -lvulkan is needed.
ML_RT_DIR := ext/ml
ML_RT_BUILD := $(ML_RT_DIR)/build
ML_VULKAN_SRCS := $(ML_RT_DIR)/rt_vulkan_ops.c
# The job dispatch is a freestanding Typed Alien-S leaf. That dialect reserves the rt_ symbol
# prefix, so the leaf uses vkdisp_ names and each link binds them to the adapter symbols; the
# operation list mirrors ml.vulkan_dispatch_build in lib/ml/vulkan_dispatch_build.aln. The object variable
# keeps the ML_*_LEAVES_O shape of every other leaf, because the verification wiring reader only resolves
# that shape as a rule target. ELF --defsym aliases get default visibility that --hidden on the leaf can't
# reach, so the checked-in version script beside the leaf localizes them, as ext/ml/embed does for its
# engine. The script names only the dispatch aliases, so the shared library keeps its own exports.
ML_VK_DISP_LEAVES_O := $(ML_RT_BUILD)/rt_vulkan_dispatch.o
ML_VK_DISP_MAP := $(ML_RT_DIR)/kernels/rt_vulkan_dispatch.map
# Sidecar field 3 for the dispatch leaf: ML_LEAF_TARGET, plus MACOS_MINOS on Darwin where the build uses it.
ML_VK_DISP_STAMP = $(ML_LEAF_TARGET)$(if $(DARWIN_HOST),-$(MACOS_MINOS),)
ML_VK_DISP_OPS := alloc free upload download add_f32 swiglu_f32 rmsnorm_f32 softmax_f32 rope_f32 gemm_f32 gemv_f32 q8_0_gemv embed_f32 q4_g32_gemv sdpa_f32 cast_f32_to_f16 cast_f16_to_f32 copy_strided_f32 q4_g32_gemm
ifdef DARWIN_HOST
ML_VK_DISP_FLAGS := $(ML_VK_DISP_LEAVES_O) $(foreach o,$(ML_VK_DISP_OPS),-Wl,-alias,_rt_vulkan_$(o),_vkdisp_$(o)) -Wl,-alias,_vkdisp_run_job,_rt_vulkan_run_job
else
ML_VK_DISP_FLAGS := $(ML_VK_DISP_LEAVES_O) $(foreach o,$(ML_VK_DISP_OPS),-Wl,--defsym=vkdisp_$(o)=rt_vulkan_$(o)) -Wl,--defsym=rt_vulkan_run_job=vkdisp_run_job -Wl,--version-script=$(ML_VK_DISP_MAP)
endif
ML_HOPPER_SOC_SRCS := $(ML_RT_DIR)/rt_cuda_hopper_soc.c
ML_HSOC_LEAVES_O := $(ML_RT_BUILD)/rt_hopper_soc_leaves.o
ML_HSOC_ALN_SRCS := lib/common_util.aln lib/ml/cuda_ptx_util.aln lib/sh.aln lib/ml/cuda_ops_mods/cuda_hopper_sm90a_isa.aln $(wildcard $(ML_RT_DIR)/hopper/hopper_*.aln $(ML_RT_DIR)/hopper/hopper_*.als) $(ML_RT_DIR)/hopper/emit_hopper_soc_ptx.aln
ML_HSOC_PTX_C := $(ML_RT_BUILD)/rt_cuda_hopper_soc_ptx.c
ML_KERNEL_ALN_SRCS := lib/common_util.aln lib/crypto.aln lib/crypto_ecc_vm.aln lib/crypto_field25519.aln lib/crypto_hash.aln lib/crypto_scalar25519.aln lib/ml/bin_codec.aln lib/ml/math_pure.aln lib/ml/num.aln lib/ml/cuda_ops_mods/cuda_gemm_sym.aln lib/ml/cuda_ptx_util.aln lib/ml/gpu_ir.aln lib/ml/gpu_mods/gpu_verify_v2.aln lib/ml/ptx_mods/ptx_emit.aln lib/ml/ptx_mods/ptx_emit_sm80.aln lib/ml/ptx_mods/ptx_opt.aln lib/ml/ptx_mods/ptx_parse.aln lib/ml/ptx_mods/ptx_verify_isa.aln lib/ml/ptx_mods/ptx_verify_o2.aln lib/ml/gpu_mods/gpu_math.aln lib/ptx_mods/ptx_emit_cabi.aln lib/ptx_mods/ptx_emit_cabi_sm100.aln lib/ptx_mods/ptx_emit_cabi_verify.aln lib/result.aln lib/sh.aln lib/str.aln $(filter-out %/emit_shaders_cli.aln,$(wildcard $(ML_RT_DIR)/kernels/*.aln $(ML_RT_DIR)/kernels/*.als $(ML_RT_DIR)/kernels/*_mods/*.aln $(ML_RT_DIR)/kernels/*_mods/*.als)) $(ML_RT_DIR)/kernels/TOPIC-FOLDERS
ML_GEN_PTX_NAMES := rt_cuda_gemm_sym_ptx.h rt_cublaslt_fp8_ptx.h rt_cuda_swish_ln_ptx.h rt_cuda_jagged_bmm_attn_ptx.h rt_cuda_sm90a_wgmma_ptx.h \
	rt_nccl_p2p_ptx.h rt_dist_shm_dma_ptx.h rt_cublaslt_silu_ptx.h rt_dist_oneshot_mm_ptx.h rt_cuda_8gpu_scale_ptx.h \
	rt_cuda_kernels_ptx.h rt_cuda_recsys_v2_ptx.h rt_cuda_recsys_ptx.h rt_cuda_lora_ptx.h rt_cuda_paged_attn_ptx.h \
	rt_cuda_plan_ops_ptx.h rt_cuda_conv1d_direct_ptx.h rt_cuda_nvfp4_ptx.h rt_cuda_flash_attn_ptx.h rt_cuda_jagged_attn_ptx.h \
	rt_cuda_serve_ext_ptx.h rt_cuda_tts_ptx.h rt_cuda_pretrain_ptx.h rt_cuda_vit_fused_ptx.h rt_cuda_xform_ops_ptx.h \
	rt_cuda_video_dit_ptx.h rt_cuda_vision_vit_ptx.h rt_cuda_qwen3_moe_ptx.h rt_cuda_flux_ptx.h rt_cuda_flash_b128_ptx.h \
	rt_cuda_flash_det_ptx.h rt_cuda_ann_ptx.h rt_cuda_w8a8_ptx.h rt_cuda_rl_ptx.h rt_cuda_llama3_ptx.h \
	rt_cuda_deltanet_ptx.h rt_cuda_dcn_prod_ptx.h rt_cuda_skinny_gemm_ptx.h rt_cuda_mla_fp8_ptx.h rt_cuda_omni_talker_ptx.h \
	rt_cuda_hstu_prefix_ptx.h rt_cuda_flash_fa4_sm100_ptx.h rt_cuda_awq_gptq_ptx.h rt_cuda_moe_ptx.h rt_cuda_quant_suite_ptx.h \
	rt_cuda_sparse24_ptx.h rt_cublaslt_fp4_ptx.h rt_cuda_flash_bwd_v2_ptx.h rt_cuda_moe_w4_tc_ptx.h rt_cuda_whisper_ptx.h \
	rt_cuda_omni_ptx.h rt_cuda_deepseek_mla_ptx.h rt_cuda_recsys_quant_ptx.h rt_cuda_vlm_ptx.h rt_cuda_ep8_train_ptx.h \
	rt_cuda_mamba2_ptx.h rt_cuda_train_fused_ptx.h rt_cuda_mxfp4_ptx.h rt_safetensors_ptx.h rt_cuda_sampling_ptx.h \
	rt_cuda_llama4_ptx.h rt_cuda_flash_fa4_cg2_sm100_ptx.h rt_bulk_io_ptx.h rt_cuda_streams_ptx.h rt_dist_twoshot_gen_ptx.h \
	rt_cuda_qwen3_tp8_ptx.h rt_cuda_qwen3_vl_tp8_ptx.h rt_cuda_llama3_argmax_ptx.h rt_cuda_llama3_pp_ptx.h \
	rt_nccl_opt_ptx.h rt_q3_bf16_moe_ptx.h rt_cuda_grammar_ptx.h rt_cuda_llama3_tp4_ptx.h rt_cuda_colred_ptx.h \
	rt_dist_fast_ptx.h rt_dist_oneshot_p2p_ptx.h rt_cuda_topk_fast_ptx.h \
	rt_recsys_e2e_fp8_ptx.h rt_dw_stream_ptx_gen.h rt_cuda_cast_ptx.h rt_recsys_e2e_ptx_gen.h \
	rt_cuda_shampoo_ptx_gen.h rt_cuda_optim_guard_ptx.h rt_hybrid_tbe_ptx.h rt_cuda_interact_bmm_ptx.h \
	rt_cuda_tbe_fast_ptx.h rt_cuda_hstu_fast_ptx.h \
	rt_cuda_fp8_qgemm_ptx.h rt_cuda_quant_matmul_ptx.h rt_cuda_kv_xfer_ptx.h rt_cuda_quant_ptx.h \
	rt_cuda_quant_w4_turbo_ptx.h rt_cuda_kimi_fp8_ptx.h rt_cuda_kv_quant_ptx.h rt_cuda_elastic_tbe_ptx.h rt_cuda_optim_ptx.h
ML_GEN_PTX_HEADERS := $(addprefix $(ML_RT_BUILD)/,$(ML_GEN_PTX_NAMES))
ML_GEN_PTX_STAMP := $(ML_RT_BUILD)/.gen_ptx_stamp
# Full import closure of emit_shaders_cli.aln, which writes both shader headers.
ML_SHADER_CLI_ALN_SRCS := lib/sh.aln lib/str.aln $(addprefix $(ML_RT_DIR)/kernels/,emit_shaders_cli.aln emit_llm_mods/emit_ml_ptx_path.aln \
	emit_vision_mods/emit_vulkan_spirv_core.aln emit_vision_mods/emit_vulkan_spirv.aln emit_llm_mods/emit_metal_msl.aln)
ML_GEN_SPIRV_HEADER := $(ML_RT_BUILD)/rt_vulkan_spirv_gen.h
ML_SPV_LEAVES_O := $(ML_RT_BUILD)/vulkan_spirv_leaves.o
ML_DLPACK_LEAVES_O := $(ML_RT_BUILD)/rt_dlpack_leaves.o
ML_DW_LEAVES_O := $(ML_RT_BUILD)/rt_dw_stream_leaves.o
ML_CK_LEAVES_O := $(ML_RT_BUILD)/rt_cuda_kernels_leaves.o
ML_XF_LEAVES_O := $(ML_RT_BUILD)/rt_cuda_xform_leaves.o
ML_W2D_LEAVES_OBJS := $(ML_CK_LEAVES_O) $(ML_XF_LEAVES_O)
ML_W2G_FFI_LEAVES_O := $(ML_RT_BUILD)/rt_w2g_ffi_leaves.o
ML_W2G_MOE_LEAVES_O := $(ML_RT_BUILD)/rt_w2g_moe_leaves.o
ML_W2G_PT_LEAVES_O := $(ML_RT_BUILD)/rt_w2g_pretrain_leaves.o
ML_W2G_AWQ_LEAVES_O := $(ML_RT_BUILD)/rt_w2g_awq_leaves.o
ML_W2G_RT_OBJS := $(ML_W2G_MOE_LEAVES_O) $(ML_W2G_PT_LEAVES_O) $(ML_W2G_AWQ_LEAVES_O)
ML_W2G_LEAVES_OBJS := $(ML_W2G_FFI_LEAVES_O) $(ML_W2G_RT_OBJS)
ML_VD_LEAVES_O := $(ML_RT_BUILD)/rt_video_dit_leaves.o
ML_JAG_LEAVES_O := $(ML_RT_BUILD)/rt_jagged_attn_leaves.o
ML_DN_LEAVES_O := $(ML_RT_BUILD)/rt_deltanet_leaves.o
ML_W2E_LEAVES_OBJS := $(ML_VD_LEAVES_O) $(ML_JAG_LEAVES_O) $(ML_DN_LEAVES_O)
ML_NV_LEAVES_O := $(ML_RT_BUILD)/rt_nvfp4_leaves.o
ML_TTS_LEAVES_O := $(ML_RT_BUILD)/rt_tts_leaves.o
ML_FLX_LEAVES_O := $(ML_RT_BUILD)/rt_flux_leaves.o
ML_VIT_LEAVES_O := $(ML_RT_BUILD)/rt_vit_leaves.o
ML_QS_LEAVES_O := $(ML_RT_BUILD)/rt_quant_suite_leaves.o
ML_W2F_LEAVES_OBJS := $(ML_NV_LEAVES_O) $(ML_TTS_LEAVES_O) $(ML_FLX_LEAVES_O) $(ML_VIT_LEAVES_O) $(ML_QS_LEAVES_O)
ML_CMN_LEAVES_O := $(ML_RT_BUILD)/rt_common_leaves.o
ML_DIST_LEAVES_O := $(ML_RT_BUILD)/rt_dist_leaves.o
ML_DMA_LEAVES_O := $(ML_RT_BUILD)/rt_dist_shm_dma_leaves.o
ML_DG_LEAVES_O := $(ML_RT_BUILD)/rt_dist_graph_leaves.o
ML_W2H_LEAVES_OBJS := $(ML_CMN_LEAVES_O) $(ML_DIST_LEAVES_O) $(ML_DMA_LEAVES_O) $(ML_DG_LEAVES_O)
ML_W5A_CP_LEAVES_O := $(ML_RT_BUILD)/w5a_cuda_plan_leaves.o
ML_W5A_LD_LEAVES_O := $(ML_RT_BUILD)/w5a_llama3_dist_leaves.o
ML_W5A_MD_LEAVES_O := $(ML_RT_BUILD)/w5a_metal_dw_recsys_leaves.o
ML_W5A_LEAVES_OBJS := $(ML_W5A_CP_LEAVES_O) $(ML_W5A_LD_LEAVES_O) $(ML_W5A_MD_LEAVES_O)
ML_OPS_PLAN_LEAVES_O := $(ML_RT_BUILD)/rt_ops_plan_leaves.o
ML_PLAIN_LEAVES_OBJS := $(ML_OPS_PLAN_LEAVES_O)
ML_CPU_LEAVES_OBJS := $(ML_PLAIN_LEAVES_OBJS)
ML_GEMM_LEAVES_O := $(ML_RT_BUILD)/rt_gemm_leaves.o
ML_NEON_LEAVES_O := $(ML_RT_BUILD)/rt_neon_leaves.o
ML_QD_LEAVES_O := $(ML_RT_BUILD)/rt_qdecode_leaves.o
ML_QDL_LEAVES_O := $(ML_RT_BUILD)/rt_qdecode_loop_leaves.o
ML_PW_LEAVES_O := $(ML_RT_BUILD)/rt_path_wire_leaves.o
ML_CE_LEAVES_O := $(ML_RT_BUILD)/rt_ckpt_e2e_leaves.o
ML_W1B_LEAVES_OBJS := $(ML_GEMM_LEAVES_O) $(ML_NEON_LEAVES_O) $(ML_QD_LEAVES_O) $(ML_QDL_LEAVES_O) $(ML_PW_LEAVES_O) $(ML_CE_LEAVES_O)
ML_W7_DL_LEAVES_O := $(ML_RT_BUILD)/rt_w7_dlpack_leaves.o
ML_W7_FP_LEAVES_O := $(ML_RT_BUILD)/rt_w7_featprep_leaves.o
ML_W7_IN_LEAVES_O := $(ML_RT_BUILD)/rt_w7_interact_leaves.o
ML_W7_DLPACK_FEAT_RT_OBJS := $(ML_W7_FP_LEAVES_O) $(ML_W7_IN_LEAVES_O)
ML_W7_DLPACK_FEAT_LEAVES_OBJS := $(ML_W7_DL_LEAVES_O) $(ML_W7_DLPACK_FEAT_RT_OBJS)
ML_W2_RT_OBJS := $(ML_W1B_LEAVES_OBJS) $(ML_W2D_LEAVES_OBJS) $(ML_W2G_RT_OBJS) $(ML_W2E_LEAVES_OBJS) $(ML_W2F_LEAVES_OBJS) $(ML_W2H_LEAVES_OBJS) $(ML_W5A_LEAVES_OBJS) $(ML_W7_DLPACK_FEAT_RT_OBJS) $(ML_CPU_LEAVES_OBJS)
ML_W2_LEAVES_OBJS := $(ML_W1B_LEAVES_OBJS) $(ML_W2D_LEAVES_OBJS) $(ML_W2G_LEAVES_OBJS) $(ML_W2E_LEAVES_OBJS) $(ML_W2F_LEAVES_OBJS) $(ML_W2H_LEAVES_OBJS) $(ML_W5A_LEAVES_OBJS) $(ML_W7_DLPACK_FEAT_LEAVES_OBJS) $(ML_CPU_LEAVES_OBJS)
ML_ST_BULKIO_LEAVES_O := $(ML_RT_BUILD)/rt_st_bulkio_leaves.o
ML_W3A_LEAVES_OBJS := $(ML_ST_BULKIO_LEAVES_O)
ML_CB_LEAVES_O := $(ML_RT_BUILD)/rt_cublas_leaves.o
ML_LT_LEAVES_O := $(ML_RT_BUILD)/rt_cublaslt_leaves.o
ML_FP8_LEAVES_O := $(ML_RT_BUILD)/rt_cublaslt_fp8_leaves.o
ML_FP4_LEAVES_O := $(ML_RT_BUILD)/rt_cublaslt_fp4_leaves.o
ML_W3B_LEAVES_OBJS := $(ML_CB_LEAVES_O) $(ML_LT_LEAVES_O) $(ML_FP8_LEAVES_O) $(ML_FP4_LEAVES_O)
ML_HR8_LEAVES_O := $(ML_RT_BUILD)/rt_dist_hostred_8gpu_leaves.o
ML_OS_LEAVES_O := $(ML_RT_BUILD)/rt_dist_oneshot_leaves.o
ML_P2P_LEAVES_O := $(ML_RT_BUILD)/rt_nccl_p2p_leaves.o
ML_W3C_LEAVES_OBJS := $(ML_HR8_LEAVES_O) $(ML_OS_LEAVES_O) $(ML_P2P_LEAVES_O)
ML_STM_LEAVES_O := $(ML_RT_BUILD)/rt_streams_leaves.o
ML_L3TP_LEAVES_O := $(ML_RT_BUILD)/rt_llama3_tp4_leaves.o
ML_EP8_LEAVES_O := $(ML_RT_BUILD)/rt_ep8_train_leaves.o
ML_SK_LEAVES_O := $(ML_RT_BUILD)/rt_skinny_gemm_leaves.o
ML_W3D_LEAVES_OBJS := $(ML_STM_LEAVES_O) $(ML_L3TP_LEAVES_O) $(ML_EP8_LEAVES_O) $(ML_SK_LEAVES_O)
ML_W3_LEAVES_OBJS := $(ML_W3A_LEAVES_OBJS) $(ML_W3B_LEAVES_OBJS) $(ML_W3C_LEAVES_OBJS) $(ML_W3D_LEAVES_OBJS)
ML_CPU_DARWIN_HIDE := -Wl,-unexported_symbol,_mlops_*
ML_W3_DARWIN_HIDE := \
	-Wl,-unexported_symbol,_stp_as_* -Wl,-unexported_symbol,_st_as_* -Wl,-unexported_symbol,_bio_as_* -Wl,-unexported_symbol,_stio_* \
	-Wl,-unexported_symbol,_cb_as_* -Wl,-unexported_symbol,_lt_as_* -Wl,-unexported_symbol,_fp8_as_* -Wl,-unexported_symbol,_fp4_as_* \
	-Wl,-unexported_symbol,_hr_as_* -Wl,-unexported_symbol,_s8_as_* -Wl,-unexported_symbol,_os_as_* -Wl,-unexported_symbol,_p2p_as_* \
	-Wl,-unexported_symbol,_stm_as_* -Wl,-unexported_symbol,_l3tp_as_* -Wl,-unexported_symbol,_ep8_as_* -Wl,-unexported_symbol,_sk_as_*
ML_W4D_VLM_LEAVES_O := $(ML_RT_BUILD)/rt_w4d_vlm_vit_rl_leaves.o
ML_W4D_QFP8_LEAVES_O := $(ML_RT_BUILD)/rt_w4d_quant_fp8_leaves.o
ML_W4D_FA4_LEAVES_O := $(ML_RT_BUILD)/rt_w4d_fa4_shm_rq_leaves.o
ML_W4D_LEAVES_OBJS := $(ML_W4D_VLM_LEAVES_O) $(ML_W4D_QFP8_LEAVES_O) $(ML_W4D_FA4_LEAVES_O)
ML_W4E_MTL_LEAVES_O := $(ML_RT_BUILD)/rt_w4e_metal_ffi_leaves.o
ML_W4E_CUDA_LEAVES_O := $(ML_RT_BUILD)/rt_w4e_cuda_ops_leaves.o
ML_W4E_LEAVES_OBJS := $(ML_W4E_MTL_LEAVES_O) $(ML_W4E_CUDA_LEAVES_O)
ML_W4A_CG_LEAVES_O := $(ML_RT_BUILD)/rt_cuda_graph_leaves.o
ML_W4A_FA_LEAVES_O := $(ML_RT_BUILD)/rt_cuda_flash_attn_leaves.o
ML_W4A_SH_LEAVES_O := $(ML_RT_BUILD)/rt_cuda_shampoo_leaves.o
ML_W4A_MX_LEAVES_O := $(ML_RT_BUILD)/rt_cuda_mxfp4_leaves.o
ML_W4A_CGP_LEAVES_O := $(ML_RT_BUILD)/rt_cuda_cg_patch_leaves.o
ML_W4B_SMP_LEAVES_O := $(ML_RT_BUILD)/rt_sampling_leaves.o
ML_W4B_ANN_LEAVES_O := $(ML_RT_BUILD)/rt_ann_leaves.o
ML_W4B_WH_LEAVES_O := $(ML_RT_BUILD)/rt_whisper_leaves.o
ML_W4B_W8A8_LEAVES_O := $(ML_RT_BUILD)/rt_w8a8_leaves.o
ML_W4B_L3_LEAVES_O := $(ML_RT_BUILD)/rt_llama3_leaves.o
ML_W4B_HSTU_LEAVES_O := $(ML_RT_BUILD)/rt_hstu_prefix_leaves.o
ML_W4C_MLA_LEAVES_O := $(ML_RT_BUILD)/rt_w4c_mla_serve_leaves.o
ML_W4C_OMNI_LEAVES_O := $(ML_RT_BUILD)/rt_w4c_omni_mamba2_leaves.o
ML_W4C_MIG_LEAVES_O := $(ML_RT_BUILD)/rt_w4c_mig_recsysv2_leaves.o
ML_W4C_Q3_LEAVES_O := $(ML_RT_BUILD)/rt_w4c_qwen3_dcn_leaves.o
ML_W4_LEAVES_OBJS := $(ML_W4A_CG_LEAVES_O) $(ML_W4A_FA_LEAVES_O) $(ML_W4A_SH_LEAVES_O) $(ML_W4A_MX_LEAVES_O) $(ML_W4A_CGP_LEAVES_O) \
	$(ML_W4B_SMP_LEAVES_O) $(ML_W4B_ANN_LEAVES_O) $(ML_W4B_WH_LEAVES_O) $(ML_W4B_W8A8_LEAVES_O) $(ML_W4B_L3_LEAVES_O) $(ML_W4B_HSTU_LEAVES_O) \
	$(ML_W4C_MLA_LEAVES_O) $(ML_W4C_OMNI_LEAVES_O) $(ML_W4C_MIG_LEAVES_O) $(ML_W4C_Q3_LEAVES_O) \
	$(ML_W4D_LEAVES_OBJS) $(ML_W4E_LEAVES_OBJS)
ML_W7A_DYN_EMB_LEAVES_O := $(ML_RT_BUILD)/rt_dyn_emb_leaves.o
ML_W7A_PQW_LEAVES_O := $(ML_RT_BUILD)/rt_parquet_wire_leaves.o
ML_W7A_PQA_LEAVES_O := $(ML_RT_BUILD)/rt_parquet_arrow_leaves.o
ML_W7A_LEAVES_OBJS := $(ML_W7A_DYN_EMB_LEAVES_O) $(ML_W7A_PQW_LEAVES_O) $(ML_W7A_PQA_LEAVES_O)
ML_W7B_HT_LEAVES_O := $(ML_RT_BUILD)/rt_hybrid_tbe_leaves.o
ML_W7B_HSTU_LEAVES_O := $(ML_RT_BUILD)/rt_hstu_ops_leaves.o
ML_HSTU_CPU_LEAVES_O := $(ML_RT_BUILD)/rt_hstu_ops.o
ML_W7B_LEAVES_OBJS := $(ML_W7B_HT_LEAVES_O) $(ML_W7B_HSTU_LEAVES_O) $(ML_HSTU_CPU_LEAVES_O)
ML_W7C_PR1_LEAVES_O := $(ML_RT_BUILD)/rt_cpu_pr1_leaves.o
ML_W7C_ISTFT_LEAVES_O := $(ML_RT_BUILD)/rt_cpu_pr1_istft_leaves.o
ML_W7C_LEAVES_OBJS := $(ML_W7C_PR1_LEAVES_O) $(ML_W7C_ISTFT_LEAVES_O)
ML_W9B_CUDA_KV_LEAVES_O := $(ML_RT_BUILD)/rt_cuda_kv_leaves.o
ML_W9B_LEAVES_OBJS := $(ML_W9B_CUDA_KV_LEAVES_O)
ML_W9A_CPU_BF16_FFI_LEAVES_O := $(ML_RT_BUILD)/rt_cpu_bf16_ffi_leaves.o
ML_CPU_BF16_LEAVES_O := $(ML_RT_BUILD)/rt_cpu_bf16_leaves.o
ML_W9A_LEAVES_OBJS := $(ML_W9A_CPU_BF16_FFI_LEAVES_O) $(ML_CPU_BF16_LEAVES_O)
ML_C7C_VK_OPS_LEAVES_O := $(ML_RT_BUILD)/rt_vulkan_ops_leaves.o
ML_C7C_LEAVES_OBJS := $(ML_C7C_VK_OPS_LEAVES_O)
ML_W6_PLAN_PARSE_LEAVES_O := $(ML_RT_BUILD)/rt_plan_leaves_parse.o
ML_W6_PLAN_GRAPH_LEAVES_O := $(ML_RT_BUILD)/rt_plan_leaves_graph.o
ML_W6_PLAN_VALID_LEAVES_O := $(ML_RT_BUILD)/rt_plan_leaves_valid.o
ML_W6_PLAN_EXEC_LEAVES_O := $(ML_RT_BUILD)/rt_plan_leaves_exec.o
ML_W6_PLAN_MULTI_LEAVES_O := $(ML_RT_BUILD)/rt_plan_multi_leaves.o
ML_W6_PLAN_LEAVES_OBJS := $(ML_W6_PLAN_PARSE_LEAVES_O) $(ML_W6_PLAN_GRAPH_LEAVES_O) $(ML_W6_PLAN_VALID_LEAVES_O) $(ML_W6_PLAN_EXEC_LEAVES_O) $(ML_W6_PLAN_MULTI_LEAVES_O)
ML_W7_CF_CORE_LEAVES_O := $(ML_RT_BUILD)/rt_w7_cpufused_core_leaves.o
ML_W7_CF_WPACK_LEAVES_O := $(ML_RT_BUILD)/rt_w7_cpufused_wpack_leaves.o
ML_W7_CF_LLAMA_LEAVES_O := $(ML_RT_BUILD)/rt_w7_cpufused_llama_leaves.o
ML_W7_CF_VERBS_LEAVES_O := $(ML_RT_BUILD)/rt_w7_cpufused_verbs_leaves.o
ML_W7_CPUFUSED_LEAVES_OBJS := $(ML_W7_CF_CORE_LEAVES_O) $(ML_W7_CF_WPACK_LEAVES_O) $(ML_W7_CF_LLAMA_LEAVES_O) $(ML_W7_CF_VERBS_LEAVES_O)
ML_W7_ETBE_LEAVES_O := $(ML_RT_BUILD)/rt_w7_etbe_leaves.o
ML_W7_OPTIM_LEAVES_O := $(ML_RT_BUILD)/rt_w7_optim_leaves.o
ML_W7_PLANOPS_LEAVES_O := $(ML_RT_BUILD)/rt_w7_planops_leaves.o
ML_W7_CUDA_OPS_LEAVES_OBJS := $(ML_W7_ETBE_LEAVES_O) $(ML_W7_OPTIM_LEAVES_O) $(ML_W7_PLANOPS_LEAVES_O)
ML_W7_RT_WIRE_LEAVES_O := $(ML_RT_BUILD)/rt_daemon_leaves_wire.o
ML_W7_RT_COMPUTE_LEAVES_O := $(ML_RT_BUILD)/rt_daemon_leaves_compute.o
ML_W7_RT_BATCH_LEAVES_O := $(ML_RT_BUILD)/rt_daemon_leaves_batch.o
ML_W7_RT_RPC_LEAVES_O := $(ML_RT_BUILD)/rt_daemon_leaves_rpc.o
ML_W7_RT_LEAVES_OBJS := $(ML_W7_RT_WIRE_LEAVES_O) $(ML_W7_RT_COMPUTE_LEAVES_O) $(ML_W7_RT_BATCH_LEAVES_O) $(ML_W7_RT_RPC_LEAVES_O)
ML_W7_TBE_A_LEAVES_O := $(ML_RT_BUILD)/rt_w7_tbe_leaves_a.o
ML_W7_TBE_B_LEAVES_O := $(ML_RT_BUILD)/rt_w7_tbe_leaves_b.o
ML_W7_ANN_A_LEAVES_O := $(ML_RT_BUILD)/rt_w7_ann_leaves_a.o
ML_W7_ANN_B_LEAVES_O := $(ML_RT_BUILD)/rt_w7_ann_leaves_b.o
ML_TBE_CPU_LEAVES_O := $(ML_RT_BUILD)/rt_tbe_cpu_leaves.o
ML_ANN_OPS_LEAVES_O := $(ML_RT_BUILD)/rt_ann_ops_leaves.o
ML_W7_TBE_ANN_LEAVES_OBJS := $(ML_W7_TBE_A_LEAVES_O) $(ML_W7_TBE_B_LEAVES_O) $(ML_TBE_CPU_LEAVES_O) $(ML_W7_ANN_A_LEAVES_O) $(ML_W7_ANN_B_LEAVES_O) $(ML_ANN_OPS_LEAVES_O)
ML_W9C_CUDA_RECSYS_FAST_LEAVES_O := $(ML_RT_BUILD)/rt_cuda_recsys_fast_leaves.o
ML_W9C_LEAVES_OBJS := $(ML_W9C_CUDA_RECSYS_FAST_LEAVES_O)
ML_W8B_A_LEAVES_O := $(ML_RT_BUILD)/rt_w8b_cuda_core_leaves_a.o
ML_W8B_B_LEAVES_O := $(ML_RT_BUILD)/rt_w8b_cuda_core_leaves_b.o
ML_W8B_C_LEAVES_O := $(ML_RT_BUILD)/rt_w8b_cuda_core_leaves_c.o
ML_W8B_CUDA_CORE_LEAVES_OBJS := $(ML_W8B_A_LEAVES_O) $(ML_W8B_B_LEAVES_O) $(ML_W8B_C_LEAVES_O)
ML_W8A_CUBLAS_A_LEAVES_O := $(ML_RT_BUILD)/rt_w8a_cublas_leaves_a.o
ML_W8A_CUBLAS_B_LEAVES_O := $(ML_RT_BUILD)/rt_w8a_cublas_leaves_b.o
ML_W8A_CUBLAS_C_LEAVES_O := $(ML_RT_BUILD)/rt_w8a_cublas_leaves_c.o
ML_W8A_CUBLAS_LEAVES_OBJS := $(ML_W8A_CUBLAS_A_LEAVES_O) $(ML_W8A_CUBLAS_B_LEAVES_O) $(ML_W8A_CUBLAS_C_LEAVES_O)
ML_W8C_DIST_A_LEAVES_O := $(ML_RT_BUILD)/rt_w8c_dist_leaves_a.o
ML_W8C_DIST_B_LEAVES_O := $(ML_RT_BUILD)/rt_w8c_dist_leaves_b.o
ML_W8C_DIST_C_LEAVES_O := $(ML_RT_BUILD)/rt_w8c_dist_leaves_c.o
ML_W8C_DIST_LEAVES_OBJS := $(ML_W8C_DIST_A_LEAVES_O) $(ML_W8C_DIST_B_LEAVES_O) $(ML_W8C_DIST_C_LEAVES_O)
ML_C9E_LEAVES_O := $(ML_RT_BUILD)/rt_c9e_leaves.o
ML_C9E_LEAVES_OBJS := $(ML_C9E_LEAVES_O)
ML_DIST_LLM_LEAVES_O := $(ML_RT_BUILD)/rt_dist_llm_leaves.o
ML_DIST_LLM_LEAVES_OBJS := $(ML_DIST_LLM_LEAVES_O)
ML_W8F_A_LEAVES_O := $(ML_RT_BUILD)/rt_w8f_shampoo_pretrain_leaves_a.o
ML_W8F_B_LEAVES_O := $(ML_RT_BUILD)/rt_w8f_shampoo_pretrain_leaves_b.o
ML_W8F_C_LEAVES_O := $(ML_RT_BUILD)/rt_w8f_shampoo_pretrain_leaves_c.o
ML_W8F_SHAMPOO_PRETRAIN_RT_OBJS := $(ML_W8F_B_LEAVES_O) $(ML_W8F_C_LEAVES_O)
ML_W8F_SHAMPOO_PRETRAIN_LEAVES_OBJS := $(ML_W8F_A_LEAVES_O) $(ML_W8F_B_LEAVES_O) $(ML_W8F_C_LEAVES_O)
ML_W8E_IO_CKPT_A_LEAVES_O := $(ML_RT_BUILD)/rt_w8e_io_ckpt_leaves_a.o
ML_W8E_IO_CKPT_B_LEAVES_O := $(ML_RT_BUILD)/rt_w8e_io_ckpt_leaves_b.o
ML_W8E_IO_CKPT_C_LEAVES_O := $(ML_RT_BUILD)/rt_w8e_io_ckpt_leaves_c.o
ML_W8E_IO_CKPT_LEAVES_OBJS := $(ML_W8E_IO_CKPT_A_LEAVES_O) $(ML_W8E_IO_CKPT_B_LEAVES_O) $(ML_W8E_IO_CKPT_C_LEAVES_O)
ML_W10_WGMMA_LEAVES_O := $(ML_RT_BUILD)/rt_w10_wgmma_leaves.o
ML_W10_FLASH_LEAVES_O := $(ML_RT_BUILD)/rt_w10_flash_leaves.o
ML_W10_PAGED_MLA_LEAVES_O := $(ML_RT_BUILD)/rt_w10_paged_mla_leaves.o
ML_W10_HOPPER_FLASH_LEAVES_OBJS := $(ML_W10_WGMMA_LEAVES_O) $(ML_W10_FLASH_LEAVES_O) $(ML_W10_PAGED_MLA_LEAVES_O)
ML_C7B_INTERACT_LEAVES_O := $(ML_RT_BUILD)/rt_c7b_interact_leaves.o
ML_C7B_RECSYS_LEAVES_O := $(ML_RT_BUILD)/rt_c7b_recsys_e2e_leaves.o
ML_C7B_LEAVES_OBJS := $(ML_C7B_INTERACT_LEAVES_O)
ML_C7B_ALL_LEAVES_OBJS := $(ML_C7B_INTERACT_LEAVES_O) $(ML_C7B_RECSYS_LEAVES_O)
ML_W8D_NCCL_TP_EP_A_LEAVES_O := $(ML_RT_BUILD)/rt_w8d_nccl_tp_ep_leaves_a.o
ML_W8D_NCCL_TP_EP_B_LEAVES_O := $(ML_RT_BUILD)/rt_w8d_nccl_tp_ep_leaves_b.o
ML_W8D_NCCL_TP_EP_C_LEAVES_O := $(ML_RT_BUILD)/rt_w8d_nccl_tp_ep_leaves_c.o
ML_W8D_NCCL_TP_EP_LEAVES_OBJS := $(ML_W8D_NCCL_TP_EP_A_LEAVES_O) $(ML_W8D_NCCL_TP_EP_B_LEAVES_O) $(ML_W8D_NCCL_TP_EP_C_LEAVES_O)
ML_W11_OPTIM_ETBE_LEAVES_O := $(ML_RT_BUILD)/rt_w11_optim_etbe_leaves.o
ML_W11_DIST_GRAPH_LEAVES_O := $(ML_RT_BUILD)/rt_w11_dist_graph_leaves.o
ML_W11_FP8_KV_GRAPH_LEAVES_O := $(ML_RT_BUILD)/rt_w11_fp8_kv_graph_leaves.o
ML_W11_CUDA_DIST_GRAPH_LEAVES_OBJS := $(ML_W11_OPTIM_ETBE_LEAVES_O) $(ML_W11_DIST_GRAPH_LEAVES_O) $(ML_W11_FP8_KV_GRAPH_LEAVES_O)
ML_W10A_PLAN_P2_A_LEAVES_O := $(ML_RT_BUILD)/rt_w10a_plan_p2_leaves_a.o
ML_W10A_PLAN_P2_B_LEAVES_O := $(ML_RT_BUILD)/rt_w10a_plan_p2_leaves_b.o
ML_W10A_PLAN_P2_C_LEAVES_O := $(ML_RT_BUILD)/rt_w10a_plan_p2_leaves_c.o
ML_W10A_PLAN_P2_LEAVES_OBJS := $(ML_W10A_PLAN_P2_A_LEAVES_O) $(ML_W10A_PLAN_P2_B_LEAVES_O) $(ML_W10A_PLAN_P2_C_LEAVES_O)
ML_W10B_A_LEAVES_O := $(ML_RT_BUILD)/rt_w10b_path_cluster_leaves_a.o
ML_W10B_B_LEAVES_O := $(ML_RT_BUILD)/rt_w10b_path_cluster_leaves_b.o
ML_W10B_C_LEAVES_O := $(ML_RT_BUILD)/rt_w10b_path_cluster_leaves_c.o
ML_W10B_PATH_CLUSTER_LEAVES_OBJS := $(ML_W10B_A_LEAVES_O) $(ML_W10B_B_LEAVES_O) $(ML_W10B_C_LEAVES_O)
ML_W10C_A_LEAVES_O := $(ML_RT_BUILD)/rt_w10c_cuda_attn_opt_leaves_a.o
ML_W10C_B_LEAVES_O := $(ML_RT_BUILD)/rt_w10c_cuda_attn_opt_leaves_b.o
ML_W10C_C_LEAVES_O := $(ML_RT_BUILD)/rt_w10c_cuda_attn_opt_leaves_c.o
ML_W10C_CUDA_ATTN_OPT_LEAVES_OBJS := $(ML_W10C_A_LEAVES_O) $(ML_W10C_B_LEAVES_O) $(ML_W10C_C_LEAVES_O)
ML_W10D_SH_CG_A_LEAVES_O := $(ML_RT_BUILD)/rt_w10d_cuda_shampoo_cg_leaves_a.o
ML_W10D_SH_CG_B_LEAVES_O := $(ML_RT_BUILD)/rt_w10d_cuda_shampoo_cg_leaves_b.o
ML_W10D_SH_CG_LEAVES_OBJS := $(ML_W10D_SH_CG_A_LEAVES_O) $(ML_W10D_SH_CG_B_LEAVES_O)
ML_C8B_CONV1D_LEAVES_O := $(ML_RT_BUILD)/rt_c8b_conv1d_leaves.o
ML_C8B_TTS_LEAVES_O := $(ML_RT_BUILD)/rt_c8b_tts_leaves.o
ML_C8B_AUDIO_OMNI_LEAVES_O := $(ML_RT_BUILD)/rt_c8b_audio_omni_leaves.o
ML_C8B_LEAVES_OBJS := $(ML_C8B_CONV1D_LEAVES_O) $(ML_C8B_TTS_LEAVES_O) $(ML_C8B_AUDIO_OMNI_LEAVES_O)
# Common prefix of the W4 verification, stale checks and runtime link lists.
ML_W4_COMMON_OBJS := $(ML_W4_LEAVES_OBJS) $(ML_W7A_LEAVES_OBJS) $(ML_W7B_LEAVES_OBJS) $(ML_W7C_LEAVES_OBJS) \
	$(ML_W9B_LEAVES_OBJS) $(ML_W9A_LEAVES_OBJS) $(ML_C7C_LEAVES_OBJS) $(ML_W6_PLAN_LEAVES_OBJS) \
	$(ML_W7_CPUFUSED_LEAVES_OBJS) $(ML_W7_CUDA_OPS_LEAVES_OBJS) $(ML_W7_RT_LEAVES_OBJS) $(ML_W7_TBE_ANN_LEAVES_OBJS) \
	$(ML_W9C_LEAVES_OBJS) $(ML_W8B_CUDA_CORE_LEAVES_OBJS) $(ML_W8A_CUBLAS_LEAVES_OBJS) $(ML_W8C_DIST_LEAVES_OBJS) $(ML_C9E_LEAVES_OBJS)
ML_C7A_RT_LIB_LEAVES_O := $(ML_RT_BUILD)/rt_lib_ffi_leaves.o
ML_C7A_RT_LIB_LEAVES_OBJS := $(ML_C7A_RT_LIB_LEAVES_O)
ML_GEN_MSL_HEADER := $(ML_RT_BUILD)/rt_metal_msl_gen.h
ML_RT_HEADERS := $(wildcard $(ML_RT_DIR)/*.h)
ML_RT_CFLAGS ?= -O2
ML_RT_FLAGS := -std=c11 $(ML_RT_CFLAGS) $(if $(filter -O3 -Ofast,$(ML_RT_CFLAGS)),-DRT_TBE_VECTOR_LOOPS) -ffp-contract=off -fno-fast-math -Wall -Wextra -Werror -DALIEN_ML_WITH_VULKAN -DALIEN_ML_WITH_HOPPER_SOC -DALIEN_ML_HAVE_NEON_GEMM_LEAVES -DALIEN_ML_HAVE_QDECODE_LEAVES -DALIEN_ML_HAVE_W2C_LEAVES -DALIEN_ML_HAVE_W2D_LEAVES -DALIEN_ML_HAVE_W2G_LEAVES -DALIEN_ML_HAVE_W2E_LEAVES -DALIEN_ML_HAVE_W2F_LEAVES -DALIEN_ML_HAVE_W2H_LEAVES -DALIEN_ML_HAVE_W5A_LEAVES -DALIEN_ML_HAVE_W3A_LEAVES -DALIEN_ML_HAVE_W3B_LEAVES -DALIEN_ML_HAVE_W3C_LEAVES -DALIEN_ML_HAVE_W3D_LEAVES -DALIEN_ML_HAVE_W4A_LEAVES -DALIEN_ML_HAVE_W4B_LEAVES -DALIEN_ML_HAVE_W4C_LEAVES -DALIEN_ML_HAVE_W4D_LEAVES -DALIEN_ML_HAVE_W4E_LEAVES -DALIEN_ML_HAVE_W7A_LEAVES -DALIEN_ML_HAVE_W7B_LEAVES -DALIEN_ML_HAVE_W7C_LEAVES -DALIEN_ML_HAVE_CUDA_KV_LEAVES -DALIEN_ML_HAVE_CPU_BF16_FFI_LEAVES -DALIEN_ML_HAVE_VULKAN_OPS_LEAVES -DALIEN_ML_HAVE_W6_PLAN_LEAVES -DALIEN_ML_HAVE_W7_CPUFUSED_LEAVES -DALIEN_ML_HAVE_W7_CUDA_OPS_LEAVES -DALIEN_ML_HAVE_W7_RT_LEAVES -DALIEN_ML_HAVE_W7_TBE_ANN_LEAVES -DALIEN_ML_HAVE_CUDA_RECSYS_FAST_LEAVES -DALIEN_ML_HAVE_W8B_CUDA_CORE_LEAVES -DALIEN_ML_HAVE_W8A_CUBLAS_LEAVES -DALIEN_ML_HAVE_W8C_DIST_LEAVES -DALIEN_ML_HAVE_C9E_LEAVES -DALIEN_ML_HAVE_DIST_LLM_LEAVES -DALIEN_ML_HAVE_W8F_SHAMPOO_PRETRAIN_LEAVES -DALIEN_ML_HAVE_W8E_IO_CKPT_LEAVES -DALIEN_ML_HAVE_W7_DLPACK_FEAT_LEAVES -DALIEN_ML_HAVE_W10_HOPPER_FLASH_LEAVES -DALIEN_ML_HAVE_W8D_NCCL_TP_EP_LEAVES -DALIEN_ML_HAVE_RT_OPS_LEAVES -DALIEN_ML_HAVE_C7B_LEAVES -DALIEN_ML_HAVE_W11_CUDA_DIST_GRAPH_LEAVES -DALIEN_ML_HAVE_W10A_PLAN_P2_LEAVES -DALIEN_ML_HAVE_W10B_PATH_CLUSTER_LEAVES -DALIEN_ML_HAVE_W10C_CUDA_ATTN_OPT_LEAVES -DALIEN_ML_HAVE_W10D_CUDA_SHAMPOO_CG_LEAVES -DALIEN_ML_HAVE_C8B_LEAVES -DALIEN_ML_HAVE_C7A_RT_LIB_LEAVES
ML_RT_LIBS := -pthread -ldl -lm
ML_RT_SHARED := -shared
# Build-time PTX packing (tools/scripts/ptx/pack-ptx.aln, docs/cli-and-tooling.md): the runtime is compiled from a
# generated overlay of ext/ml in which every large embedded PTX literal is an LZMA blob, decoded per module at load
# time by ext/ml/rt_ptx_codec.h (shrinks alien-ml-rt / libalien_ml_rt.so about 4.6x). ML_RT_PACK_PTX=0 builds the
# unpacked sources directly. Apple Silicon has no CUDA device: skip both memory-intensive NVIDIA emitters
# and packing an empty pool there by default. Metal and Vulkan use a separate shader CLI. With ML_GEN_PTX=0
# and ML_HSOC_GEN_PTX=0 the runtime still needs build/alien for the freestanding Typed Alien-S leaf objects;
# sym-GEMM, FP8 cuBLASLt, Swish-LN, jagged BMM/attn, sm_90a WGMMA, NCCL P2P, SHM DMA, one-shot multimem,
# 8-GPU scale, vec/half kernels, RecSys v1/v2, LoRA, paged-attn, serve-ext, TTS, pretrain, ViT fused/vision,
# xform-ops, video-DiT, Qwen3-MoE, Flux, Flash-B128/det, ANN, and plan-ops/RecSys CUDA paths fail closed
# with ERR_NO_CUDA, and cuBLASLt SiLU falls back to standard cuBLASLt.
ML_RT_PACK_PTX ?= $(if $(DARWIN_HOST),0,1)
ML_HSOC_GEN_PTX ?= $(if $(DARWIN_HOST),0,$(ML_RT_PACK_PTX))
ML_GEN_PTX ?= $(if $(DARWIN_HOST),0,1)
ML_GEN_SPIRV ?= 1
ML_GEN_MSL ?= 1
# Wave C1 freestanding Typed Alien-S Metal leaves (ext/ml/kernels/rt_cuda_mods/rt_vk_metal_leaves.aln), linked on Darwin only.
ML_C1_VK_MTL_LEAVES_O := $(ML_RT_BUILD)/rt_vk_metal_leaves.o
ML_C1_METAL_OBJS :=
ML_PTXZ_DIR := $(ML_RT_BUILD)/ptx_z
ML_PTXZ_STAMP := $(ML_PTXZ_DIR)/.stamp
ifeq ($(ML_HSOC_GEN_PTX),1)
ML_RT_FLAGS += -DRT_HSOC_HAVE_GENERATED_PTX
ML_HSOC_PTX_DEP := $(ML_HSOC_PTX_C)
else
ML_HSOC_PTX_DEP :=
endif
ifeq ($(ML_GEN_PTX),1)
ML_RT_FLAGS += -DALIEN_ML_HAVE_GENERATED_PTX
ML_GEN_PTX_DEP := $(ML_GEN_PTX_STAMP) $(ML_GEN_PTX_HEADERS)
else
ML_GEN_PTX_DEP :=
endif
ifeq ($(ML_GEN_SPIRV),1)
ML_RT_FLAGS += -DALIEN_ML_HAVE_GENERATED_SPIRV
ML_GEN_SPIRV_DEP := $(ML_GEN_SPIRV_HEADER) $(ML_SPV_LEAVES_O)
ML_GEN_SPIRV_OBJ := $(ML_SPV_LEAVES_O)
else
ML_GEN_SPIRV_DEP :=
ML_GEN_SPIRV_OBJ :=
endif
ifeq ($(ML_GEN_MSL),1)
ML_RT_FLAGS += -DALIEN_ML_HAVE_GENERATED_MSL
ML_GEN_MSL_DEP := $(ML_GEN_MSL_HEADER)
else
ML_RT_FLAGS += -DALIEN_ML_NO_GEN_MSL=1
ML_GEN_MSL_DEP :=
endif
ifeq ($(ML_RT_PACK_PTX),1)
ML_RT_SRC_DIR := $(ML_PTXZ_DIR)
ML_PTX_CODEC_LEAVES_O := $(ML_RT_BUILD)/rt_ptx_codec_leaves.o
ML_RT_PACK_DEP := $(ML_PTXZ_STAMP) $(ML_PTX_CODEC_LEAVES_O)
ML_RT_PACK_INC := -include $(ML_RT_DIR)/rt_ptx_codec.h -DRT_PTXZ_HAVE_POOL
ML_RT_PACK_OBJ := $(ML_PTX_CODEC_LEAVES_O)
else
ML_RT_SRC_DIR := $(ML_RT_DIR)
ML_PTX_CODEC_LEAVES_O :=
ML_RT_PACK_DEP :=
ML_RT_PACK_INC :=
ML_RT_PACK_OBJ :=
endif
ML_RT_VULKAN_BUILD_SRCS = $(patsubst $(ML_RT_DIR)/%,$(ML_RT_SRC_DIR)/%,$(ML_VULKAN_SRCS))
ML_RT_HOPPER_SOC_BUILD_SRCS = $(patsubst $(ML_RT_DIR)/%,$(ML_RT_SRC_DIR)/%,$(ML_HOPPER_SOC_SRCS))
# Records ML_RT_PACK_PTX; rewritten only when it changes, so toggling it rebuilds both binaries.
ML_RT_PACK_MODE := $(ML_RT_BUILD)/.pack_mode
ifdef DARWIN_HOST
ML_RT_METAL := $(ML_RT_BUILD)/rt_metal_ops.o
ML_RT_LIBS := -framework Metal -framework Foundation
ML_RT_SHARED := -dynamiclib -install_name @rpath/libalien_ml_rt.so
ML_RT_FLAGS += -arch arm64 -mmacosx-version-min=$(MACOS_MINOS)
ML_C1_METAL_OBJS := $(ML_C1_VK_MTL_LEAVES_O)

$(ML_RT_BUILD)/rt_metal_ops.o: $(ML_RT_DIR)/rt_metal_ops.m $(ML_RT_HEADERS) $(ML_GEN_MSL_DEP) $(ML_RT_PACK_MODE) Makefile
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ "$(ML_GEN_MSL)" = "1" ]; then if [ -L "$(ML_GEN_MSL_HEADER)" ] || [ ! -f "$(ML_GEN_MSL_HEADER)" ]; then echo "ERROR: generated Metal MSL header missing or symlinked: $(ML_GEN_MSL_HEADER)" >&2; exit 1; fi; fi; \
	if [ -L "$@" ]; then echo "ERROR: symlinked Metal object refused: $@" >&2; exit 1; fi
	mkdir -p $(ML_RT_BUILD)
	$(CC) $(ML_RT_FLAGS) -DALIEN_ML_HAVE_C1_METAL_LEAVES -I$(ML_RT_BUILD) -fPIC -fobjc-arc -c $< -o $@
endif

.PHONY: ml-runtime ml-cpu-leaves test-ml-vulkan test-dw-stream ptx-check alien-serve
ml-runtime: $(ML_RT_BUILD)/alien-ml-rt $(ML_RT_BUILD)/libalien_ml_rt.so
# Builds only the freestanding W1C CPU leaf object (ext/ml/build/rt_ops_plan_leaves.o) for direct compiles of alien_ml_rt{,_lib}.c.
ml-cpu-leaves: $(ML_CPU_LEAVES_OBJS)

# The Pure Alien runtime of ext/ml/rt_aln/. On Linux ml-runtime publishes the CPU daemon and the
# library at the default paths through the canonical rules below, with a legacy GPU companion
# beside the daemon, while these side targets keep their own names for a pair or an
# explicit output. They still must not overwrite a default artifact,
# so the daemon takes the -pure name that lib/ml/runtime_build.aln already publishes for a checkout,
# and the shared library keeps its SONAME in a folder of its own. The defaults alone don't prove
# that, because all three outputs can be overridden, so ML_PURE_PATH_SH below checks each one.
# One builder owns all three shapes, and this file has no copy of its recipe. It stages only lib/,
# ext/ml/rt_aln/ and the kernel emitters, so no legacy C source or leaf object can reach either link,
# and it audits the stripped ELF before it publishes anything. The targets are phony because the
# builder's stamp, not make's timestamps, decides what is current: the stamp covers every staged
# source, the tools, the target and the link settings, which no prerequisite list here could do
# without duplicating the builder's manifest. A current single artifact is a cache hit rather than a
# rebuild, and ml-rt-pure on an unchanged tree leaves its daemon on the same inode. The pair has no
# cache of its own: ml-runtime-pure stages both artifacts afresh and replaces current/ as one
# generation, so a warm pair run does change the inodes in there.
# ml-runtime-pure publishes both artifacts as one generation in $(ML_PURE_RT_DIR)/current/, so a late
# failure leaves the previous pair whole instead of pairing a new daemon with an old library.
# The builder makes native ELF for x86-64 and AArch64 Linux only, and an explicit build request on any
# other host fails there rather than quietly producing something else. ALIEN_CC, not CC, selects the
# native driver that links the Alien objects; no C source is compiled.
# The bridge defines the whole 93-symbol contract, so the ELF audit is a real gate now rather
# than an expected failure. Shrinking the export list was never the fix, and it still isn't.
ML_PURE_RT_DAEMON ?= $(ML_RT_BUILD)/alien-ml-rt-pure
ML_PURE_RT_LIB ?= $(ML_RT_BUILD)/pure-lib/libalien_ml_rt.so
ML_PURE_RT_DIR ?= $(ML_RT_BUILD)/pure
ML_PURE_BUILDER := $(ML_RT_DIR)/rt_aln/builder/runtime_build.aln
ML_PURE_TOOLS := build/alien-compiler build/alien build/alien-run
ML_PURE_RUN = PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir $(ML_RT_DIR)/rt_aln $(ML_PURE_BUILDER)
# Hand each recipe the caller's literal value. A default from this file expands normally, while an
# override from the command line or the environment goes through $(value ...) and single-quote
# escaping, so out/output$b stays out/output$b instead of quietly becoming out/output. Exporting the
# variables wouldn't do that, because make would already have expanded them by then.
ML_PURE_RT_DAEMON_RAW = $(if $(filter file,$(origin ML_PURE_RT_DAEMON)),$(ML_PURE_RT_DAEMON),$(value ML_PURE_RT_DAEMON))
ML_PURE_RT_LIB_RAW = $(if $(filter file,$(origin ML_PURE_RT_LIB)),$(ML_PURE_RT_LIB),$(value ML_PURE_RT_LIB))
ML_PURE_RT_DIR_RAW = $(if $(filter file,$(origin ML_PURE_RT_DIR)),$(ML_PURE_RT_DIR),$(value ML_PURE_RT_DIR))
ml_pure_q = '$(subst ','\'',$(1))'
define ML_PURE_NL


endef
ML_PURE_RT_DAEMON_SET = $(if $(findstring $(ML_PURE_NL),$(ML_PURE_RT_DAEMON_RAW)),echo "ERROR: ML_PURE_RT_DAEMON must not contain a newline" >&2; exit 1,ML_PURE_RT_DAEMON=$(call ml_pure_q,$(ML_PURE_RT_DAEMON_RAW)))
ML_PURE_RT_LIB_SET = $(if $(findstring $(ML_PURE_NL),$(ML_PURE_RT_LIB_RAW)),echo "ERROR: ML_PURE_RT_LIB must not contain a newline" >&2; exit 1,ML_PURE_RT_LIB=$(call ml_pure_q,$(ML_PURE_RT_LIB_RAW)))
ML_PURE_RT_DIR_SET = $(if $(findstring $(ML_PURE_NL),$(ML_PURE_RT_DIR_RAW)),echo "ERROR: ML_PURE_RT_DIR must not contain a newline" >&2; exit 1,ML_PURE_RT_DIR=$(call ml_pure_q,$(ML_PURE_RT_DIR_RAW)))
# Check one output before anything touches the filesystem, and refuse the spellings that would
# overwrite a default. The builder keeps the caller's path exactly as given. That matters more than it
# looks, because the builder refuses a symlinked output, stamp, lock or directory through lstat and
# O_NOFOLLOW, and handing it a resolved path would hide the link and let it replace whatever the link
# pointed at. So normalization happens here only to say no, never to rewrite the destination.
# The guard refuses a ".." segment outright, because a missing parent in front of one defeats every
# lstat after it: missing/../link doesn't resolve at all until the builder creates missing/, and then
# the link is suddenly there. No caller in the tree spells an output that way, and an absolute path
# says the same thing without the hole. The guard then walks every prefix of the raw path and refuses
# a symlink in any of them, including a dangling final link. It then compares two normalized forms
# against the legacy daemon and library, at both the build directory the caller can move and the
# fixed ext/ml/build/ location, so moving ML_RT_BUILD can never hide a default artifact.
# Lexical normalization (realpath -s -m on Linux) collapses ".",
# ".." and repeated slashes, which catches ext/ml/build/pure/../alien-ml-rt. Canonical normalization
# (realpath -m) also resolves links elsewhere in the tree, so a real directory that ext/ml/build points
# at can't be written to by its real name either. _rp_m walks the same components where BSD realpath
# has no -m. An empty value is refused before all of that: the builder joins a relative path onto the
# working directory, so an empty ML_PURE_RT_DIR would publish current/ in the checkout root, and the
# pair directory can't be the checkout root itself, however that's spelled. The pair guard also judges
# both files the builder would publish, not just their parent: with ext/ml/build linked into
# OUT/current, the directory OUT looks innocent while OUT/current/alien-ml-rt is the legacy daemon.
# Side outputs count as outputs too. A single build also writes <out>.pure.sha256 and <out>.pure.lock,
# and a pair writes current/.pure-pair beside .pure-pair.lock, so a legacy artifact linked to any of
# those names would otherwise be replaced by a stamp while the named output looked perfectly safe.
# Embedded newlines get refused as well, since no diagnostic or manifest can name such a path cleanly.
define ML_PURE_PATH_SH
$(CACHE_PORTABLE_SH); \
ml_pure_lex() { if [ "$(HOST_OS)" = Linux ]; then realpath -s -m -- "$$1"; else _rp_m "$$1"; fi; }; \
ml_pure_rp() { if [ "$(HOST_OS)" = Linux ]; then realpath -m -- "$$1"; else _rp_m "$$1"; fi; }; \
ml_pure_links() { \
	ml_pure_rest=$$2; ml_pure_pref=; \
	case "$$ml_pure_rest" in /*) ml_pure_pref=/; ml_pure_rest=$${ml_pure_rest#/};; esac; \
	while [ -n "$$ml_pure_rest" ]; do \
		ml_pure_piece=$${ml_pure_rest%%/*}; \
		case "$$ml_pure_rest" in */*) ml_pure_rest=$${ml_pure_rest#*/};; *) ml_pure_rest=;; esac; \
		case "$$ml_pure_piece" in '') continue;; ..) printf 'ERROR: %s must not contain a ".." segment (given: %s); spell the Pure Alien runtime output without one, as an absolute path if it sits outside the checkout\n' "$$1" "$$2" >&2; return 1;; esac; \
		if [ -z "$$ml_pure_pref" ] || [ "$$ml_pure_pref" = / ]; then ml_pure_pref="$$ml_pure_pref$$ml_pure_piece"; \
		else ml_pure_pref="$$ml_pure_pref/$$ml_pure_piece"; fi; \
		if [ -L "$$ml_pure_pref" ]; then \
			printf 'ERROR: %s goes through the symlink %s (given: %s); refusing to build the Pure Alien runtime through a link\n' \
				"$$1" "$$ml_pure_pref" "$$2" >&2; return 1; \
		fi; \
	done; \
}; \
ml_pure_one() { \
	if [ -z "$$2" ]; then \
		printf 'ERROR: %s must not be empty; refusing to build the Pure Alien runtime at an implicit path\n' "$$1" >&2; return 1; \
	fi; \
	ml_pure_nl=$$(printf '\n.'); ml_pure_nl=$${ml_pure_nl%.}; ml_pure_cr=$$(printf '\r.'); ml_pure_cr=$${ml_pure_cr%.}; \
	case "$$2" in *"$$ml_pure_nl"*|*"$$ml_pure_cr"*) printf 'ERROR: %s must not contain a newline\n' "$$1" >&2; return 1;; esac; \
	ml_pure_links "$$1" "$$2" || return 1; \
	ml_pure_lex_out=$$(ml_pure_lex "$$2") || { printf 'ERROR: %s cannot be normalized: %s\n' "$$1" "$$2" >&2; return 1; }; \
	ml_pure_out=$$(ml_pure_rp "$$2") || { printf 'ERROR: %s cannot be normalized: %s\n' "$$1" "$$2" >&2; return 1; }; \
	for ml_pure_legacy in "$(ML_RT_BUILD)/alien-ml-rt" "$(ML_RT_BUILD)/libalien_ml_rt.so" "ext/ml/build/alien-ml-rt" "ext/ml/build/libalien_ml_rt.so"; do \
		ml_pure_leg_lex=$$(ml_pure_lex "$$ml_pure_legacy") || return 1; \
		ml_pure_leg=$$(ml_pure_rp "$$ml_pure_legacy") || return 1; \
		if [ "$$ml_pure_lex_out" = "$$ml_pure_leg_lex" ] || [ "$$ml_pure_out" = "$$ml_pure_leg" ]; then \
			printf 'ERROR: %s points to the default artifact %s (given: %s); refusing to overwrite it with the Pure Alien runtime\n' \
				"$$1" "$$ml_pure_legacy" "$$2" >&2; return 1; \
		fi; \
	done; \
}; \
ml_pure_path() { \
	ml_pure_one "$$1" "$$2" || return 1; \
	if [ -n "$${3:-}" ]; then \
		if [ "$$ml_pure_lex_out" = "$$(ml_pure_lex .)" ] || [ "$$ml_pure_out" = "$$(ml_pure_rp .)" ]; then \
			printf 'ERROR: %s must not be the checkout root (given: %s); refusing to publish current/ there\n' "$$1" "$$2" >&2; return 1; \
		fi; \
		for ml_pure_name in current/alien-ml-rt current/libalien_ml_rt.so current/.pure-pair .pure-pair.lock; do \
			ml_pure_one "$$1" "$$2/$$ml_pure_name" || return 1; \
		done; \
	else \
		ml_pure_one "$$1" "$$2.pure.sha256" || return 1; \
		ml_pure_one "$$1" "$$2.pure.lock" || return 1; \
	fi; \
}
endef
.PHONY: ml-rt-pure ml-lib-pure ml-runtime-pure test-ml-rt-aln-pure
ml-rt-pure: $(ML_PURE_TOOLS) $(ML_PURE_BUILDER)
	@set -eu; $(ML_PURE_RT_DAEMON_SET); $(ML_PURE_PATH_SH); ml_pure_path ML_PURE_RT_DAEMON "$$ML_PURE_RT_DAEMON"; \
	$(SCRIPT_CACHE_SH); $(ML_PURE_RUN) --repo . --out "$$ML_PURE_RT_DAEMON" --kind daemon
ml-lib-pure: $(ML_PURE_TOOLS) $(ML_PURE_BUILDER)
	@set -eu; $(ML_PURE_RT_LIB_SET); $(ML_PURE_PATH_SH); ml_pure_path ML_PURE_RT_LIB "$$ML_PURE_RT_LIB"; \
	$(SCRIPT_CACHE_SH); $(ML_PURE_RUN) --repo . --out "$$ML_PURE_RT_LIB" --kind shared
ml-runtime-pure: $(ML_PURE_TOOLS) $(ML_PURE_BUILDER)
	@set -eu; $(ML_PURE_RT_DIR_SET); $(ML_PURE_PATH_SH); ml_pure_path ML_PURE_RT_DIR "$$ML_PURE_RT_DIR" root; \
	$(SCRIPT_CACHE_SH); $(ML_PURE_RUN) --build . "$$ML_PURE_RT_DIR"
# The build hook alone, which tests/ml/run_ml_tests.aln also discovers among the rt_aln suites. It
# exercises the real builder, compiler and linker on isolated fixtures, including a complete fixture
# ABI and the cache and pair publication faults. The library switch suite beside it isn't duplicated
# here: test-ml-cpu already discovers it among the rt_aln suites, and this target stays the one suite
# whose completion marker the recipe below can require by name.
# That is deliberately not a build of today's runtime either: ml-rt-pure, ml-lib-pure and
# ml-runtime-pure are the targets that answer for the runtime itself, and one of them failing is a
# cutover gate, not a reason for this suite to stop running. The binary and its log live in one private
# temporary folder for the whole run, and the recipe believes the output as well as the status. Any
# [FAIL] anywhere in the output fails here, as does a FAIL: marker, just as run_ml_tests.aln fails them.
# So does a run without the suite's completion marker, because the fingerprint checks alone print
# plenty of [PASS] lines before the native integration even starts. The only other way out is the
# suite printing paired [SKIP] and [SKIP-NATIVE] lines when a native tool or arch isn't present.
# The shared runner script is also wired into `make test` via tools/xa_run_tests_suites.aln.
test-ml-rt-aln-pure: $(ML_PURE_TOOLS) tests/ml/run_rt_aln_pure.aln tests/ml/rt_aln/builder/p3_runtime_build_hook_test.aln
	@set -eu; \
	$(SCRIPT_CACHE_SH); d=$$(mktemp -d); trap 'rm -rf -- "$$d"' EXIT; trap 'exit 1' HUP INT TERM; \
	log="$$d/out.log"; rcf="$$d/rc"; \
	( rc=0; TMPDIR="$$d" PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/ml/run_rt_aln_pure.aln 2>&1 || rc=$$?; printf '%s\n' "$$rc" >"$$rcf" ) | tee "$$log"; \
	rc=$$(cat "$$rcf" 2>/dev/null || printf '1'); \
	if [ "$$rc" -ne 0 ]; then exit "$$rc"; fi; \
	if grep -qE '\[FAIL\]|FAIL:' "$$log"; then \
	  echo "[FAIL] test-ml-rt-aln-pure: failure marker in output" >&2; exit 1; \
	fi; \
	if ! grep -qxF '[PASS] P3_RUNTIME_BUILD_HOOK' "$$log" && ! grep -qE '^\[SKIP\] ' "$$log"; then \
	  echo "[FAIL] test-ml-rt-aln-pure: exited 0 without [PASS] P3_RUNTIME_BUILD_HOOK or [SKIP]" >&2; exit 1; \
	fi

define ML_NL


endef
ML_SQ := '
ML_SQ_ESC := '\''
ML_HASH := \#
ML_CC_Q = $(if $(filter err,$(ML_CAN_BUILD_ML_RT_LIB)),'',$(ML_SQ)$(subst $(ML_SQ),$(ML_SQ_ESC),$(CC))$(ML_SQ))
ML_CC_ENC = $(subst $(ML_NL),%0A,$(subst %,%25,$(CC)))
ML_CC_ENC_Q = '$(subst $(ML_SQ),$(ML_SQ_ESC),$(ML_CC_ENC))'
# Parse argv[0] of single-line CC using the exact 3-state POSIX quote/escape rules of lib/ml/cabi_harness.aln (no eval).
# Multiline CC values (literal LF or CR) fail closed because Make recipe commands cannot invoke multiline $(CC) safely.
ML_CC_PARSE := $(shell CC_ENC=$(ML_CC_ENC_Q) awk 'BEGIN{r=ENVIRON["CC_ENC"];if(index(r,"%0A")>0||index(r,"\r")>0){print "ERR:multiline CC is not supported";exit 0;}s="";n=length(r);i=1;while(i<=n){if(substr(r,i,3)=="%25"){s=s "%";i+=3;}else{s=s substr(r,i,1);i++;}}n=length(s);i=1;m=0;w="";ht=0;gf=0;sq=sprintf("%c",39);dl=sprintf("%c",36);bt=sprintf("%c",96);while(i<=n){c=substr(s,i,1);if(m==1){if(c==sq){m=0;i++;}else{if(!gf)w=w c;i++;}}else if(m==2){if(c=="\""){m=0;i++;}else if(c=="\\"){if(i<n){nx=substr(s,i+1,1);if(nx=="\""||nx=="\\"||nx==dl||nx==bt){if(!gf)w=w nx;i+=2;}else{if(!gf)w=w "\\" nx;i+=2;}}else{print "ERR:unterminated escape in double quote";exit 0;}}else{if(!gf)w=w c;i++;}}else{if(c==" "||c=="\t"){if(ht){gf=1;ht=0;}i++;}else if(c==sq){m=1;ht=1;i++;}else if(c=="\""){m=2;ht=1;i++;}else if(c=="\\"){if(i<n){nx=substr(s,i+1,1);if(!gf)w=w nx;ht=1;i+=2;}else{print "ERR:trailing unescaped backslash";exit 0;}}else{if(!gf)w=w c;ht=1;i++;}}}if(m==1){print "ERR:unterminated single quote";}else if(m==2){print "ERR:unterminated double quote";}else if((!gf&&!ht)||w==""){print "ERR:empty compiler command";}else{print "OK:" w;}}')
ML_CC_PARSE_Q = '$(subst $(ML_SQ),$(ML_SQ_ESC),$(value ML_CC_PARSE))'
ML_CAN_BUILD_ML_RT_LIB := $(shell P=$(ML_CC_PARSE_Q); if [ "$${P$(ML_HASH)ERR:}" != "$$P" ]; then echo err; else EXE="$${P$(ML_HASH)OK:}"; if [ -z "$$EXE" ]; then echo err; elif [ -z "$(DARWIN_HOST)" ] && ! command -v ar >/dev/null 2>&1; then echo 0; elif [ "$${EXE$(ML_HASH)*/}" != "$$EXE" ]; then if [ -x "$$EXE" ] && [ -f "$$EXE" ]; then echo 1; else echo 0; fi; else p=$$(command -v -- "$$EXE" 2>/dev/null || true); if [ -n "$$p" ] && [ -x "$$p" ] && [ -f "$$p" ]; then echo 1; else echo 0; fi; fi; fi)
ML_DLPACK_LIVE_DEP := $(if $(filter 1,$(ML_CAN_BUILD_ML_RT_LIB)),$(ML_RT_BUILD)/libalien_ml_rt.so)

ifdef DARWIN_HOST
ML_LEAF_TARGET ?= aarch64-apple-darwin
else ifneq ($(filter aarch64 arm64,$(HOST_ARCH)),)
ML_LEAF_TARGET ?= aarch64-linux
else
ML_LEAF_TARGET ?= x86-64-linux
endif

# Optional C ABI gate, built against the same shared library used by callers (shares top-level Make DAG).
ALIEN_DW_TEST_COMPILER ?= $(CURDIR)/build/alien
ML_DW_COMPILER_DEP := $(if $(filter $(CURDIR)/build/alien build/alien,$(ALIEN_DW_TEST_COMPILER)),build/alien)
ML_DW_COMPILER_OK := $(if $(ML_DW_COMPILER_DEP),1,$(shell test -f '$(subst $(ML_SQ),$(ML_SQ_ESC),$(ALIEN_DW_TEST_COMPILER))' && test -x '$(subst $(ML_SQ),$(ML_SQ_ESC),$(ALIEN_DW_TEST_COMPILER))' && echo 1 || echo 0))
ML_DW_STREAM_DEPS := $(if $(filter 1,$(ML_CAN_BUILD_ML_RT_LIB)),$(if $(filter 1,$(ML_DW_COMPILER_OK)),$(ML_DW_COMPILER_DEP) build/alien-run $(ML_RT_BUILD)/libalien_ml_rt.so))

test-dw-stream: $(ML_DW_STREAM_DEPS)
	@set -eu; P=$(ML_CC_PARSE_Q); \
	if [ "$(ML_CAN_BUILD_ML_RT_LIB)" = "err" ]; then \
		printf '[FAIL] test-dw-stream: invalid CC: %s\n' "$${P#ERR:}" >&2; \
		exit 1; \
	elif [ "$(ML_CAN_BUILD_ML_RT_LIB)" != "1" ] || ! test -f "$(ALIEN_DW_TEST_COMPILER)" || ! test -x "$(ALIEN_DW_TEST_COMPILER)" || ! test -f build/alien-run || ! test -x build/alien-run; then \
		if [ "$${RT_DW_REQUIRE_CUDA:-}" = "1" ]; then \
			printf '[FAIL] test-dw-stream: RT_DW_REQUIRE_CUDA=1 requires %s%s, %s, and build/alien-run\n' "$${P#OK:}" '$(if $(DARWIN_HOST),, and ar)' '$(ALIEN_DW_TEST_COMPILER)' >&2; \
			exit 1; \
		fi; \
		printf '[SKIP] test-dw-stream: requires %s%s, build/alien, and build/alien-run\n' "$${P#OK:}" '$(if $(DARWIN_HOST),, and ar)'; \
	else \
		CC=$(ML_CC_Q) ALIEN_BIN="$(ALIEN_DW_TEST_COMPILER)" ALIEN_ML_RT_LIBDIR="$(abspath $(ML_RT_BUILD))" \
			build/alien-run --lib-dir lib tests/ml/ffi/m15_dw_stream_ffi_test.aln; \
	fi
	@set -eu; P=$(ML_CC_PARSE_Q); \
	if [ "$(ML_CAN_BUILD_ML_RT_LIB)" = "err" ]; then \
		printf '[FAIL] test-dw-stream wrappers: invalid CC: %s\n' "$${P#ERR:}" >&2; \
		exit 1; \
	elif [ "$(ML_CAN_BUILD_ML_RT_LIB)" != "1" ] || ! test -f "$(ALIEN_DW_TEST_COMPILER)" || ! test -x "$(ALIEN_DW_TEST_COMPILER)"; then \
		printf '[SKIP] test-dw-stream wrappers: requires %s%s and a prebuilt Alien compiler\n' "$${P#OK:}" '$(if $(DARWIN_HOST),, and ar)'; \
	else \
		tmp=$$(mktemp -d); trap 'rm -rf "$$tmp"' EXIT; \
		printf '%s\n' '#include <stddef.h>' '#include "rt_ffi_api.h"' \
			'_Static_assert(RT_FFI_OK == 0 && RT_FFI_SHUTDOWN == 1 && RT_FFI_E_INVAL == -1 && RT_FFI_E_CLOSED == -3 && RT_FFI_E_STALE == -7, "ALDW status codes in dw_stream_ffi_fork_test.aln");' \
			'_Static_assert(RT_FFI_DW_TARGETS == 6 && RT_FFI_I32 == 2, "ALDW target count and CSR dtype in dw_stream_ffi_fork_test.aln");' \
			'#define O(f, n) offsetof(RtFfiDwConfig, f) == 8 * n' \
			'_Static_assert(sizeof(RtFfiDwConfig) == 104 && O(batch_size, 0) && O(d_dense, 1) && O(n_tables, 2) && O(n_uhm_seqs, 3) && O(uhm_max_len, 4) && O(n_task_labels, 5), "ALDW config layout 0-5");' \
			'_Static_assert(O(backend, 6) && O(repeat, 7) && O(sparse_offset_dtype, 8) && O(max_sparse_ids, 9) && O(max_uhm_ids, 10) && O(max_frame_bytes, 11) && O(hash_seed, 12), "ALDW config layout 6-12");' \
			'_Static_assert(sizeof(RtFfiDwBatch) == 16 && offsetof(RtFfiDwBatch, sequence) == 0 && offsetof(RtFfiDwBatch, sparse_ids) == 8, "ALDW batch layout");' \
			| $(CC) -std=c11 -I$(ML_RT_DIR) -fsyntax-only -x c -; \
		for t in dw_stream_ffi_test dw_stream_ffi_fork_test; do \
			"$(ALIEN_DW_TEST_COMPILER)" --target "$(ML_LEAF_TARGET)" --lib-dir lib --file tests/ml/ffi/$$t.aln --out-obj "$$tmp/$$t.o"; \
			$(CC) "$$tmp/$$t.o" "$(abspath $(ML_RT_BUILD))/libalien_ml_rt.so" -Wl,-rpath,"$(abspath $(ML_RT_BUILD))" -o "$$tmp/$$t" -pthread -ldl -lm; \
		done; \
		export LD_LIBRARY_PATH="$(abspath $(ML_RT_BUILD))" DYLD_LIBRARY_PATH="$(abspath $(ML_RT_BUILD))"; \
		printf '%s\n' "$$tmp/fixture.aldw" | "$$tmp/dw_stream_ffi_test"; \
		out=$$("$$tmp/dw_stream_ffi_fork_test" "$$tmp/fixture.aldw"); printf '%s\n' "$$out"; \
		os=$$(uname -s); test -n "$$os"; \
		if [ "$$os" != Linux ]; then \
			printf '%s\n' "$$out" | grep -q '^\[SKIP\] ALDW fork descriptor checks'; \
		else \
			printf '%s\n' "$$out" | grep -q 'ALDW C validation and fork PASS'; \
			if command -v valgrind >/dev/null 2>&1; then \
				out=$$(DEBUGINFOD_URLS= valgrind --error-exitcode=99 --exit-on-first-error=yes --leak-check=full --errors-for-leak-kinds=definite,indirect --trace-children=yes \
					--log-file="$$tmp/vg.%p.%n.log" "$$tmp/dw_stream_ffi_fork_test" "$$tmp/fixture.aldw"); \
				printf '%s\n' "$$out"; printf '%s\n' "$$out" | grep -q 'ALDW C validation and fork PASS'; \
				if grep -lE 'ERROR SUMMARY: [1-9]|Invalid (read|write|free)|uninitialised|Conditional jump|Syscall param|Mismatched free|(definitely|indirectly) lost in' "$$tmp"/vg.*.log; then \
					cat "$$tmp"/vg.*.log >&2; exit 1; fi; \
				test "$$(grep -l 'ERROR SUMMARY: 0 errors' "$$tmp"/vg.*.log | wc -l)" -ge 2; \
				printf '[PASS] ALDW fork test (parent, pre-exec child and verdict re-exec) under Valgrind Memcheck: 0 errors, 0 definite/indirect leaks\n'; \
			else printf '[SKIP] ALDW fork test Valgrind Memcheck: valgrind not found\n'; fi; \
		fi; \
	fi

alien-serve: build/alien-serve
# The model servers import up to about 90 modules each, so take every module of the packages they come from. An import from
# another package has to be named here; tests/tooling/tool_inputs_test.aln checks that.
ALN_SERVE_LIBS := $(wildcard lib/*.aln lib/*.als lib/*_mods/*.aln lib/*_mods/*.als lib/ml/*.aln lib/ml/*.als lib/ml/*_mods/*.aln lib/ml/*_mods/*.als) \
	lib/devtools/mod_path.aln
build/alien-serve: tools/ml/alien_serve.aln $(ALN_SERVE_LIBS) build/alien build/alien-compiler Makefile | build
	build/alien --acr -O2 --lib-dir lib --file tools/ml/alien_serve.aln --out-elf $@

# Parallel worker count (1..16; default 4; 1 runs serially) for test-ml-serve, test-ml-train, and test-ml-vulkan.
# Override with e.g. `make test-ml-train ML_DOMAIN_TEST_JOBS=2`. Validated at Make parse time (matching DW_TEST_JOBS)
# so invalid values never pass extra flags to the runner.
ML_DOMAIN_TEST_JOBS ?= 4
ML_DOMAIN_JOBS := $(strip $(value ML_DOMAIN_TEST_JOBS))
ML_DOMAIN_JOB_VALUES := 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16
ML_DOMAIN_JOBS_GUARD = $(if $(filter-out 1,$(words $(ML_DOMAIN_JOBS)))$(filter-out $(ML_DOMAIN_JOB_VALUES),$(ML_DOMAIN_JOBS)),$(error ML_DOMAIN_TEST_JOBS must be one integer in 1..16))
ML_DOMAIN_JOBS_CHECK := $(if $(filter test-ml-serve test-ml-train test-ml-vulkan,$(MAKECMDGOALS)),$(ML_DOMAIN_JOBS_GUARD))
ML_DOMAIN_MAKE := $(MAKE)
# MAKE is passed literally via single-quote escaping; shell $ expansion in MAKE is intentionally not re-evaluated.
ML_DOMAIN_MAKE_SHQ = $(ML_SQ)$(subst $(ML_SQ),$(ML_SQ_ESC),$(ML_DOMAIN_MAKE))$(ML_SQ)
# Enable literal '+' prefix at Make parse time so pipe-style jobserver FDs reach sub-makes,
# EXCEPT under dry-run/question/touch modes (-n, -q, -t, or combined short flags like -nq / -nt).
ML_MAKE_FLAGS_W1 := $(firstword $(MAKEFLAGS))
ML_MAKE_SHORT_FLAGS := $(if $(findstring =,$(ML_MAKE_FLAGS_W1)),,$(filter-out --%,$(ML_MAKE_FLAGS_W1)))
ifeq ($(findstring n,$(ML_MAKE_SHORT_FLAGS))$(findstring q,$(ML_MAKE_SHORT_FLAGS))$(findstring t,$(ML_MAKE_SHORT_FLAGS)),)
ML_DOMAIN_USE_PLUS := 1
endif
# Compiles run_ml_domain_tests.aln into the per-run temp dir and executes the native binary directly
# (avoiding alien-run stdout buffering so CI streams [START]/[PASS]/[FAIL] live) in its own session/process
# group (setsid + env --default-signal on Linux, probed set -m fallback on macOS) with an exact per-run
# ALIEN_DOMAIN_RUN_TAG so signals or runner crashes reap surviving workers before removing the temp root
# without ever signalling a reaped bare PID or an already-empty process group.
# Limits: (1) on macOS (no /proc), any child that leaves the process group (setsid) escapes cleanup even if
# it kept ALIEN_DOMAIN_RUN_TAG; on Linux, a child that calls both setsid(2) and env -i escapes without
# cgroups/subreaper; (2) POSIX kill(2) has no atomic pidfd/PGID-fd send, so a tiny race window remains
# between the kill -0 / /proc starttime+environ re-verification and kill(2).
define ML_DOMAIN_RUN_SH
_td=$$(mktemp -d "$${TMPDIR:-/tmp}/ml_domain_par.XXXXXX"); \
_td=$$(CDPATH= cd -P -- "$$_td" && pwd -P); \
_rnd=$$(dd if=/dev/urandom bs=8 count=1 2>/dev/null | od -An -tx1 2>/dev/null | tr -d ' \n' || true); \
[ -n "$$_rnd" ] || _rnd=$$(date +%s); \
_tag="ml_dom_$$$$_$${_rnd}_end"; \
_pid=""; _is_pg=0; _grp_gone=0; _reaped=0; _done=0; _rc=0; \
_pid_st() { [ -r "/proc/$$1/stat" ] || return 1; tr '\n' ' ' < "/proc/$$1/stat" 2>/dev/null | sed 's/.*) //' | awk '{print $$20}'; }; \
_pid_has_tag() { [ -r "/proc/$$1/environ" ] || return 1; tr '\n\0' '\001\n' < "/proc/$$1/environ" 2>/dev/null | grep -Fqx -- "ALIEN_DOMAIN_RUN_TAG=$${_tag}"; }; \
_tag_pids() { [ -d /proc ] || return 0; for _p in $$(grep -la -- "ALIEN_DOMAIN_RUN_TAG=$${_tag}" /proc/[0-9]*/environ 2>/dev/null | sed 's|^/proc/||;s|/environ$$||' | awk -v s="$$$$" '$$1!=s{print $$1}'); do if _pid_has_tag "$$_p"; then _st=$$(_pid_st "$$_p" || true); [ -n "$$_st" ] && printf '%s:%s\n' "$$_p" "$$_st"; fi; done || true; }; \
_kill_tag() { for _ps in $$(_tag_pids); do _p="$${_ps%%:*}"; _st="$${_ps#*:}"; if [ "$$(_pid_st "$$_p" || true)" = "$$_st" ] && _pid_has_tag "$$_p"; then kill -s "$$1" -- "$$_p" 2>/dev/null || true; fi; done; }; \
_grp_alive() { [ -n "$$_pid" ] || return 1; if [ "$$_is_pg" = 1 ] && [ "$$_grp_gone" = 0 ] && { [ "$$_reaped" = 0 ] || [ "$$_rc" -ne 0 ]; }; then if kill -0 -- -"$$_pid" 2>/dev/null; then return 0; else _grp_gone=1; fi; fi; [ "$$_reaped" = 0 ] && kill -0 -- "$$_pid" 2>/dev/null; }; \
_sig_grp() { [ -n "$$_pid" ] || return 0; if [ "$$_is_pg" = 1 ] && [ "$$_grp_gone" = 0 ] && { [ "$$_reaped" = 0 ] || [ "$$_rc" -ne 0 ]; }; then if kill -0 -- -"$$_pid" 2>/dev/null; then kill -s "$$1" -- -"$$_pid" 2>/dev/null || _grp_gone=1; else _grp_gone=1; fi; fi; if [ "$$_reaped" = 0 ] && kill -0 -- "$$_pid" 2>/dev/null; then kill -s "$$1" -- "$$_pid" 2>/dev/null || true; fi; }; \
_reap_live() { _sig_grp TERM; _kill_tag TERM; _w=0; while [ "$$_w" -lt 20 ]; do if ! _grp_alive && [ -z "$$(_tag_pids)" ]; then break; fi; sleep 0.05; _w=$$((_w + 1)); done; _sig_grp KILL; _kill_tag KILL; if [ "$$_reaped" = 0 ] && [ -n "$$_pid" ]; then wait "$$_pid" 2>/dev/null || true; _reaped=1; fi; rm -rf -- "$$_td"; }; \
_stop() { _rc="$$1"; trap '' INT TERM HUP; trap - EXIT; _done=1; _reap_live; exit "$$_rc"; }; \
_on_exit() { [ "$$_done" = 1 ] && return 0; trap '' INT TERM HUP; _reap_live; }; \
trap '_stop 130' INT; trap '_stop 143' TERM; trap '_stop 129' HUP; trap '_on_exit' EXIT; \
_bin="$$_td/run_ml_domain_tests"; \
TMPDIR="$$_td" PATH="$(TOOL_PATH)" build/alien --lib-dir lib --file tests/ml/runners/run_ml_domain_tests.aln --bin "$$_bin" >/dev/null; \
if command -v setsid >/dev/null 2>&1 && env --default-signal=INT --default-signal=QUIT true 2>/dev/null; then \
  set +m 2>/dev/null || true; \
  ALIEN_DOMAIN_RUN_TAG="$$_tag" PATH="$(TOOL_PATH)" setsid -- env --default-signal=INT --default-signal=QUIT "$$_bin" --tmp-root "$$_td" $(1) & _pid=$$!; \
  _is_pg=1; \
elif (set -m) 2>/dev/null; then \
  set -m; \
  ALIEN_DOMAIN_RUN_TAG="$$_tag" PATH="$(TOOL_PATH)" "$$_bin" --tmp-root "$$_td" $(1) & _pid=$$!; \
  set +m; \
  _is_pg=1; \
else \
  ALIEN_DOMAIN_RUN_TAG="$$_tag" PATH="$(TOOL_PATH)" "$$_bin" --tmp-root "$$_td" $(1) & _pid=$$!; \
fi; \
_rc=0; wait "$$_pid" || _rc=$$?; _reaped=1; \
_done=1; _reap_live; exit "$$_rc"
endef

ifdef ML_DOMAIN_USE_PLUS
test-ml-serve: build/alien build/alien-run build/alien-ir-verify $(ML_DLPACK_LIVE_DEP)
	$(ML_DOMAIN_JOBS_GUARD)
	+@set -eu; $(SCRIPT_CACHE_SH); P=$(ML_CC_PARSE_Q); \
	_cci=$$(if [ "$(ML_CAN_BUILD_ML_RT_LIB)" = "err" ]; then printf '%s' "$${P#ERR:}"; else printf '%s' "$${P#OK:}"; fi); \
	$(call ML_DOMAIN_RUN_SH,--jobs "$(ML_DOMAIN_JOBS)" --darwin $(if $(DARWIN_HOST),1,0) --can-build-rt "$(ML_CAN_BUILD_ML_RT_LIB)" --cc $(ML_CC_Q) --cc-info "$$_cci" --rt-libdir "$(ML_RT_BUILD)" --make $(ML_DOMAIN_MAKE_SHQ) serve)
else
test-ml-serve: build/alien build/alien-run build/alien-ir-verify $(ML_DLPACK_LIVE_DEP)
	$(ML_DOMAIN_JOBS_GUARD)
	@set -eu; $(SCRIPT_CACHE_SH); P=$(ML_CC_PARSE_Q); \
	_cci=$$(if [ "$(ML_CAN_BUILD_ML_RT_LIB)" = "err" ]; then printf '%s' "$${P#ERR:}"; else printf '%s' "$${P#OK:}"; fi); \
	$(call ML_DOMAIN_RUN_SH,--jobs "$(ML_DOMAIN_JOBS)" --darwin $(if $(DARWIN_HOST),1,0) --can-build-rt "$(ML_CAN_BUILD_ML_RT_LIB)" --cc $(ML_CC_Q) --cc-info "$$_cci" --rt-libdir "$(ML_RT_BUILD)" --make $(ML_DOMAIN_MAKE_SHQ) serve)
endif

test-ml-fsm: build/alien build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir bench/ml/fsm --lib-dir tests/ml/fsm tests/ml/fsm/bench_all_test.aln

test-ml-serve-scale-abba: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --strict-types --lib-dir lib --lib-dir bench/ml/serve_scale --lib-dir tests/ml/serve_scale tests/ml/serve_scale/run_abba_test.aln

ifdef ML_DOMAIN_USE_PLUS
test-ml-train: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	$(ML_DOMAIN_JOBS_GUARD)
	+@set -eu; $(SCRIPT_CACHE_SH); \
	$(call ML_DOMAIN_RUN_SH,--jobs "$(ML_DOMAIN_JOBS)" --make $(ML_DOMAIN_MAKE_SHQ) train)
else
test-ml-train: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	$(ML_DOMAIN_JOBS_GUARD)
	@set -eu; $(SCRIPT_CACHE_SH); \
	$(call ML_DOMAIN_RUN_SH,--jobs "$(ML_DOMAIN_JOBS)" --make $(ML_DOMAIN_MAKE_SHQ) train)
endif

test-ml-dw-gpu: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	$(MAKE) -C ext/ml/dw_gpu ALIEN="$$PWD/build/alien" ALIEN_RUN="$$PWD/build/alien-run" line-gate c11-check host-test aln-test aln-ffi-check; \
	build/alien-run --lib-dir lib tests/ml/llm/m38_dw_gpu_cuda_pure_aln_test.aln; \
	build/alien-run --lib-dir lib tests/ml/llm/preload_hooks_test.aln

ml-h100-vit-mm-check: build/alien-compiler build/alien build/alien-run $(ML_RT_BUILD)/alien-ml-rt
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib --lib-dir bench/ml --lib-dir bench/ml/h100 --lib-dir bench/ml/multimodal tests/ml/vlm/test_h100_vit_mm_pure_aln.aln -- --rt $(ML_RT_BUILD)/alien-ml-rt --trap-check

# Optional CUDA gate. Check shipped PTX images even when a generator is unavailable or drifts.
ptx-check: build/alien-run
	@status=0; $(SCRIPT_CACHE_SH); \
	PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/ptx/verify-ptx-repro.aln || status=1; \
	PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/ptx/audit-all-ptx-sass.aln --fail-on-spill || status=1; \
	exit $$status

ifdef ML_DOMAIN_USE_PLUS
test-ml-vulkan: build/alien build/alien-run build/alien-ir-verify $(ML_DLPACK_LIVE_DEP)
	$(ML_DOMAIN_JOBS_GUARD)
	+@set -eu; $(SCRIPT_CACHE_SH); P=$(ML_CC_PARSE_Q); \
	_cci=$$(if [ "$(ML_CAN_BUILD_ML_RT_LIB)" = "err" ]; then printf '%s' "$${P#ERR:}"; else printf '%s' "$${P#OK:}"; fi); \
	$(call ML_DOMAIN_RUN_SH,--jobs "$(ML_DOMAIN_JOBS)" --darwin $(if $(DARWIN_HOST),1,0) --can-build-rt "$(ML_CAN_BUILD_ML_RT_LIB)" --cc $(ML_CC_Q) --cc-info "$$_cci" --rt-libdir "$(ML_RT_BUILD)" vulkan)
else
test-ml-vulkan: build/alien build/alien-run build/alien-ir-verify $(ML_DLPACK_LIVE_DEP)
	$(ML_DOMAIN_JOBS_GUARD)
	@set -eu; $(SCRIPT_CACHE_SH); P=$(ML_CC_PARSE_Q); \
	_cci=$$(if [ "$(ML_CAN_BUILD_ML_RT_LIB)" = "err" ]; then printf '%s' "$${P#ERR:}"; else printf '%s' "$${P#OK:}"; fi); \
	$(call ML_DOMAIN_RUN_SH,--jobs "$(ML_DOMAIN_JOBS)" --darwin $(if $(DARWIN_HOST),1,0) --can-build-rt "$(ML_CAN_BUILD_ML_RT_LIB)" --cc $(ML_CC_Q) --cc-info "$$_cci" --rt-libdir "$(ML_RT_BUILD)" vulkan)
endif

# Supports both relative and absolute ML_RT_BUILD; rejects any symlinked directory component, source input,
# or generated header BEFORE staging, writing, or consuming (never resolves symlinks through `cd -P`).
ML_RT_BUILD_ABS := $(abspath $(ML_RT_BUILD))
ML_CHECK_NO_SYMLINK_BUILD_SH = for p in ext ext/ml; do if [ -L "$$p" ]; then echo "ERROR: symlinked source path refused: $$p" >&2; exit 1; fi; done; for _b in "$(ML_RT_BUILD)" "$(ML_PTXZ_DIR)"; do if [ "$${_b\#/}" != "$$_b" ]; then _acc=""; _rest="$${_b\#/}"; else _acc="."; _rest="$$_b"; fi; while [ -n "$$_rest" ]; do _seg="$${_rest%%/*}"; if [ "$$_seg" = "$$_rest" ]; then _rest=""; else _rest="$${_rest\#*/}"; fi; [ -z "$$_seg" ] && continue; if [ "$$_acc" = "." ]; then _acc="$$_seg"; else _acc="$$_acc/$$_seg"; fi; if [ -L "$$_acc" ]; then echo "ERROR: symlinked build path refused: $$_acc" >&2; exit 1; fi; done; done
ML_CHECK_GEN_PTX_HEADERS_SH = $(ML_CHECK_NO_SYMLINK_BUILD_SH); if [ "$(ML_GEN_PTX)" = 1 ]; then for _h in $(ML_GEN_PTX_HEADERS); do if [ -L "$$_h" ] || [ ! -f "$$_h" ]; then echo "ERROR: generated PTX header missing or symlinked: $$_h" >&2; exit 1; fi; done; fi; if [ "$(ML_GEN_SPIRV)" = 1 ]; then if [ -L "$(ML_GEN_SPIRV_HEADER)" ] || [ ! -f "$(ML_GEN_SPIRV_HEADER)" ]; then echo "ERROR: generated SPIR-V header missing or symlinked: $(ML_GEN_SPIRV_HEADER)" >&2; exit 1; fi; fi; if [ "$(ML_GEN_MSL)" = 1 ]; then if [ -L "$(ML_GEN_MSL_HEADER)" ] || [ ! -f "$(ML_GEN_MSL_HEADER)" ]; then echo "ERROR: generated MSL header missing or symlinked: $(ML_GEN_MSL_HEADER)" >&2; exit 1; fi; fi
ML_CHECK_STAGE_INPUTS_SH = $(ML_CHECK_GEN_PTX_HEADERS_SH); for _f in $(ML_RT_DIR)/*.h $(ML_RT_DIR)/*.c $(ML_RT_DIR)/*.m; do [ -e "$$_f" ] || [ -L "$$_f" ] || continue; if [ -L "$$_f" ] || [ ! -f "$$_f" ]; then echo "ERROR: runtime source input symlinked or non-regular: $$_f" >&2; exit 1; fi; done; if [ "$(ML_HSOC_GEN_PTX)" = 1 ]; then if [ -L "$(ML_HSOC_PTX_C)" ] || [ ! -f "$(ML_HSOC_PTX_C)" ]; then echo "ERROR: Hopper SoC PTX source missing or symlinked: $(ML_HSOC_PTX_C)" >&2; exit 1; fi; fi
ML_W4_VERIFY_ONE_SH = if [ -L "$$1" ] || [ ! -f "$$1" ] || [ -L "$$1.sha256" ] || [ ! -f "$$1.sha256" ]; then echo "ERROR: missing or symlinked leaf or sidecar: $$1" >&2; exit 1; fi; _exp=$$(cut -s -d: -f2 < "$$1.sha256"); _line=$$(if command -v sha256sum >/dev/null 2>&1; then sha256sum -- "$$1"; else shasum -a 256 -- "$$1"; fi); _got=$${_line%%[[:space:]]*}; if [ -z "$$_got" ] || [ "$$_exp" != "$$_got" ]; then echo "ERROR: tampered leaf object detected: $$1" >&2; exit 1; fi
ML_W4_VERIFY_SH = $(ML_CHECK_NO_SYMLINK_BUILD_SH); for _w in $(ML_VK_DISP_LEAVES_O) $(ML_W4_COMMON_OBJS) $(ML_DIST_LLM_LEAVES_OBJS) $(ML_W8F_SHAMPOO_PRETRAIN_LEAVES_OBJS) $(ML_W8E_IO_CKPT_LEAVES_OBJS) $(ML_W10_HOPPER_FLASH_LEAVES_OBJS) $(ML_C7B_LEAVES_OBJS) $(ML_W8D_NCCL_TP_EP_LEAVES_OBJS) $(ML_W11_CUDA_DIST_GRAPH_LEAVES_OBJS) $(ML_W10A_PLAN_P2_LEAVES_OBJS) $(ML_W10B_PATH_CLUSTER_LEAVES_OBJS) $(ML_W10C_CUDA_ATTN_OPT_LEAVES_OBJS) $(ML_W10D_SH_CG_LEAVES_OBJS) $(ML_C8B_LEAVES_OBJS) $(ML_C1_METAL_OBJS) $(ML_C7A_RT_LIB_LEAVES_OBJS); do if command -v flock >/dev/null 2>&1; then if [ -L "$$_w.lock" ] || ( [ -e "$$_w.lock" ] && [ ! -f "$$_w.lock" ] ); then echo "ERROR: symlinked or non-regular leaf lock: $$_w.lock" >&2; exit 1; fi; flock -s "$$_w.lock" sh -eu -c '$(ML_W4_VERIFY_ONE_SH)' w4verify "$$_w"; else sh -eu -c '$(ML_W4_VERIFY_ONE_SH)' w4verify "$$_w"; fi; done
ML_CHECK_C1_LEAF_SRCS_SH = for _d in "$(ML_RT_DIR)/kernels" "$(ML_RT_DIR)/kernels/rt_cuda_mods"; do if [ -L "$$_d" ] || [ ! -d "$$_d" ]; then echo "ERROR: symlinked or missing C1 kernels dir refused: $$_d" >&2; exit 1; fi; done; for _k in $(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_vk_metal_leaves.aln; do if [ -L "$$_k" ] || [ ! -f "$$_k" ]; then echo "ERROR: C1 leaf source symlinked or non-regular: $$_k" >&2; exit 1; fi; done
ML_CHECK_CONSUMED_SRCS_SH = $(ML_CHECK_GEN_PTX_HEADERS_SH); for _o in $(ML_VK_DISP_LEAVES_O) $(ML_RT_METAL) $(ML_C1_METAL_OBJS) $(ML_GEN_SPIRV_OBJ) $(ML_RT_PACK_OBJ) $(ML_HSOC_LEAVES_O) $(ML_W2_LEAVES_OBJS) $(ML_W3_LEAVES_OBJS) $(ML_W4_COMMON_OBJS) $(ML_DIST_LLM_LEAVES_OBJS) $(ML_W8F_SHAMPOO_PRETRAIN_LEAVES_OBJS) $(ML_W8E_IO_CKPT_LEAVES_OBJS) $(ML_W10_HOPPER_FLASH_LEAVES_OBJS) $(ML_C7B_LEAVES_OBJS) $(ML_W8D_NCCL_TP_EP_LEAVES_OBJS) $(ML_W11_CUDA_DIST_GRAPH_LEAVES_OBJS) $(ML_W10A_PLAN_P2_LEAVES_OBJS) $(ML_W10B_PATH_CLUSTER_LEAVES_OBJS) $(ML_W10C_CUDA_ATTN_OPT_LEAVES_OBJS) $(ML_W10D_SH_CG_LEAVES_OBJS) $(ML_C8B_LEAVES_OBJS) $(ML_C7A_RT_LIB_LEAVES_OBJS); do if [ -L "$$_o" ] || [ ! -f "$$_o" ]; then echo "ERROR: consumed object symlinked or missing: $$_o" >&2; exit 1; fi; done; $(ML_W4_VERIFY_SH); if [ -L "$(ML_RT_SRC_DIR)" ] || [ ! -d "$(ML_RT_SRC_DIR)" ]; then echo "ERROR: consumed source dir missing or symlinked: $(ML_RT_SRC_DIR)" >&2; exit 1; fi; for _f in "$(ML_RT_SRC_DIR)"/*.c "$(ML_RT_SRC_DIR)"/*.h; do [ -e "$$_f" ] || [ -L "$$_f" ] || continue; if [ -L "$$_f" ] || [ ! -f "$$_f" ]; then echo "ERROR: consumed runtime source symlinked or non-regular: $$_f" >&2; exit 1; fi; done; if [ -L "$(ML_VK_DISP_MAP)" ] || [ ! -f "$(ML_VK_DISP_MAP)" ]; then echo "ERROR: consumed version script symlinked or missing: $(ML_VK_DISP_MAP)" >&2; exit 1; fi

# Emits Hopper sm_90a PTX from Pure-Alien emitters (zero checked-in PTX dumps, zero nvcc).
$(ML_HSOC_PTX_C): $(ML_HSOC_ALN_SRCS) Makefile | build/alien build/alien-run
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$@" ]; then echo "ERROR: symlinked output refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib \
		$(ML_RT_DIR)/hopper/emit_hopper_soc_ptx.aln --emit-c $@

# Emits Pure-Alien PTX overlay headers into $(ML_RT_BUILD) (zero checked-in PTX dumps, zero Python, zero nvcc).
$(ML_GEN_PTX_STAMP): $(ML_KERNEL_ALN_SRCS) Makefile | build/alien build/alien-run
	@set -eu; \
	$(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	mkdir -p "$(ML_RT_BUILD_ABS)"; \
	d="$(ML_RT_BUILD_ABS)"; \
	$(SCRIPT_CACHE_SH); TMPDIR="$$d" PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir $(ML_RT_DIR)/kernels \
		$(ML_RT_DIR)/kernels/emit_ml_ptx.aln --out-dir "$$d" --only ptx
	@touch $@

$(ML_GEN_PTX_HEADERS): $(ML_GEN_PTX_STAMP)
	@set -eu; \
	if [ -L "$@" ]; then echo "ERROR: symlinked generated PTX header refused: $@" >&2; exit 1; fi; \
	if [ ! -f "$@" ]; then \
		$(ML_CHECK_NO_SYMLINK_BUILD_SH); \
		mkdir -p "$(ML_RT_BUILD_ABS)"; \
		d="$(ML_RT_BUILD_ABS)"; \
		$(SCRIPT_CACHE_SH); TMPDIR="$$d" PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir $(ML_RT_DIR)/kernels \
			$(ML_RT_DIR)/kernels/emit_ml_ptx.aln --out-dir "$$d" --only ptx; \
		touch $(ML_GEN_PTX_STAMP); \
	fi

# Shader CLI sources wherever their topic folder is, and the topic folder marker. A file found nowhere keeps its flat path.
ML_SHADER_CLI_DEPS := $(ML_RT_DIR)/kernels/TOPIC-FOLDERS $(foreach f,$(ML_SHADER_CLI_ALN_SRCS),$(or $(wildcard $(f) $(ML_RT_DIR)/kernels/*_mods/$(notdir $(f))),$(f)))

# Emits Pure-Alien Vulkan SPIR-V 1.0 shader + opcode-LUT overlay independently of CUDA PTX overlays.
$(ML_GEN_SPIRV_HEADER): $(ML_SHADER_CLI_DEPS) Makefile | build/alien build/alien-run
	@set -eu; \
	$(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$@" ]; then echo "ERROR: symlinked generated SPIR-V header refused: $@" >&2; exit 1; fi; \
	mkdir -p "$(ML_RT_BUILD_ABS)"; \
	d="$(ML_RT_BUILD_ABS)"; \
	$(SCRIPT_CACHE_SH); TMPDIR="$$d" PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir $(ML_RT_DIR)/kernels \
		$(ML_RT_DIR)/kernels/emit_shaders_cli.aln --out-dir "$$d" --only vulkan-spirv; \
	touch "$@"

# Emits Pure-Alien Metal Shading Language (MSL) library overlay independently of CUDA PTX overlays.
$(ML_GEN_MSL_HEADER): $(ML_SHADER_CLI_DEPS) Makefile | build/alien build/alien-run
	@set -eu; \
	$(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$@" ]; then echo "ERROR: symlinked generated MSL header refused: $@" >&2; exit 1; fi; \
	mkdir -p "$(ML_RT_BUILD_ABS)"; \
	d="$(ML_RT_BUILD_ABS)"; \
	$(SCRIPT_CACHE_SH); TMPDIR="$$d" PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir $(ML_RT_DIR)/kernels \
		$(ML_RT_DIR)/kernels/emit_shaders_cli.aln --out-dir "$$d" --only metal-msl; \
	touch "$@"

# Preprocesses both runtime translation units with the exact build flags and packs their PTX literals into the
# overlay (tools/scripts/ptx/pack-ptx.aln writes ext/ml/build/ptx_z/*.{h,c,m} and MANIFEST.txt).
$(ML_PTXZ_STAMP): $(ML_RT_HEADERS) $(wildcard $(ML_RT_DIR)/*.c) $(wildcard $(ML_RT_DIR)/*.m) $(ML_HSOC_PTX_DEP) $(ML_GEN_PTX_DEP) $(ML_GEN_SPIRV_DEP) $(ML_GEN_MSL_DEP) $(ML_RT_PACK_MODE) tools/scripts/ptx/pack-ptx.aln Makefile | build/alien build/alien-run
	@set -eu; $(ML_CHECK_STAGE_INPUTS_SH); mkdir -p $(ML_PTXZ_DIR); \
	stage=$$(mktemp -d $(ML_RT_BUILD_ABS)/ptx_stage.XXXXXX); trap 'rm -rf -- "$$stage"' EXIT; \
	cp $(ML_RT_DIR)/*.h $(ML_RT_DIR)/*.c $(ML_RT_DIR)/*.m "$$stage"/; \
	if [ "$(ML_HSOC_GEN_PTX)" = 1 ]; then cp $(ML_HSOC_PTX_C) "$$stage/rt_cuda_hopper_soc_ptx.c"; fi; \
	if [ "$(ML_GEN_PTX)" = 1 ]; then cp $(ML_GEN_PTX_HEADERS) "$$stage"/; fi; \
	if [ "$(ML_GEN_SPIRV)" = 1 ]; then cp $(ML_GEN_SPIRV_HEADER) "$$stage"/; fi; \
	if [ "$(ML_GEN_MSL)" = 1 ]; then cp $(ML_GEN_MSL_HEADER) "$$stage"/; fi; \
	$(CC) $(ML_RT_FLAGS) -I"$$stage" -E "$$stage/alien_ml_rt.c" -o "$$stage/rt.i"; \
	$(CC) $(ML_RT_FLAGS) -I"$$stage" -fPIC -fvisibility=hidden -E "$$stage/alien_ml_rt_lib.c" -o "$$stage/lib.i"; \
	$(CC) $(ML_RT_FLAGS) -I"$$stage" -fPIC -fvisibility=hidden -E "$$stage/rt_cuda_hopper_soc.c" -o "$$stage/hsoc.i"; \
	$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/ptx/pack-ptx.aln --src "$$stage" \
		--out $(ML_PTXZ_DIR) --pre "$$stage/rt.i" --pre "$$stage/lib.i" --pre "$$stage/hsoc.i" --quiet; \
	touch $@

.PHONY: ml-rt-pack-mode-force
ml-rt-pack-mode-force:

ML_RT_PACK_MODE_WANT := $(ML_RT_PACK_PTX)-$(ML_HSOC_GEN_PTX)-$(ML_GEN_PTX)-$(ML_GEN_SPIRV)-$(ML_GEN_MSL)-$(if $(DARWIN_HOST),$(MACOS_MINOS),none)
ifneq ($(strip $(shell [ -f "$(ML_RT_PACK_MODE)" ] && [ ! -L "$(ML_RT_PACK_MODE)" ] && cat "$(ML_RT_PACK_MODE)" 2>/dev/null)),$(ML_RT_PACK_MODE_WANT))
$(ML_RT_PACK_MODE): ml-rt-pack-mode-force
endif
$(ML_RT_PACK_MODE):
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$@" ] || ( [ -e "$@" ] && [ ! -f "$@" ] ); then echo "ERROR: symlinked or non-regular pack-mode file refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	if [ "$$(cat $@ 2>/dev/null)" != "$(ML_RT_PACK_MODE_WANT)" ]; then \
		rm -f $(ML_RT_BUILD)/alien-ml-rt $(ML_RT_BUILD)/libalien_ml_rt.so $(ML_RT_BUILD)/rt_metal_ops.o $(ML_RT_BUILD)/libml_fs_leaves.a $(ML_PTXZ_STAMP); \
		printf '%s\n' '$(ML_RT_PACK_MODE_WANT)' > $@; \
	fi

# Freestanding Typed Alien-S SPIR-V 1.0 structural & semantic verifier leaves for ext/ml/rt_vulkan_spirv.h.
$(ML_SPV_LEAVES_O): $(ML_RT_DIR)/kernels/emit_vision_mods/vulkan_spirv_leaves.aln $(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln build/alien-compiler build/alien build/alien-run build/alien-ir-verify Makefile
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$@" ]; then echo "ERROR: symlinked leaf object refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib \
		$(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln \
		--src $(ML_RT_DIR)/kernels/emit_vision_mods/vulkan_spirv_leaves.aln --quoted-def xa-vulkan-spirv-leaves-src \
		--out $@ --alien build/alien --verifier build/alien-ir-verify

# Freestanding Typed Alien-S CRC-32 + LZMA-Alone leaves for ext/ml/rt_ptx_codec.h.
$(ML_RT_BUILD)/rt_ptx_codec_leaves.o: $(ML_RT_DIR)/rt_ptx_codec_leaves.aln $(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln build/alien-compiler build/alien build/alien-run build/alien-ir-verify Makefile
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$@" ]; then echo "ERROR: symlinked leaf object refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib \
		$(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln \
		--src $(ML_RT_DIR)/rt_ptx_codec_leaves.aln --quoted-def xa-ptx-codec-leaves-src \
		--out $@ --alien build/alien --verifier build/alien-ir-verify

# Freestanding Typed Alien-S DLPack validators & interval/pool leaves for ext/ml/alien_ml_dlpack.c.
$(ML_DLPACK_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_dlpack_leaves.aln build/alien Makefile
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$(ML_RT_DIR)/kernels" ] || [ -L "$(<D)" ] || [ -L "$<" ] || [ ! -f "$<" ]; then echo "ERROR: symlinked or missing leaf source refused: $<" >&2; exit 1; fi; \
	if [ -L "$@" ] || [ -d "$@" ]; then echo "ERROR: symlinked or directory leaf object refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	tmp=$$(mktemp "$(ML_RT_BUILD)/.rt_dlpack_leaves.XXXXXX"); trap 'rm -f -- "$$tmp"' EXIT; \
	build/alien --target "$(ML_LEAF_TARGET)" --lib --freestanding --hidden -O2 --caps ffi --verify-ir --lib-dir lib \
		--out-obj "$$tmp" --file "$<"; \
	if command -v nm >/dev/null 2>&1; then und=$$(nm -u "$$tmp"); if [ -n "$$und" ]; then echo "ERROR: undefined symbols in $@: $$und" >&2; exit 1; fi; else echo "[SKIP] nm not found; skipping UND symbol check for $@"; fi; \
	mv -f -- "$$tmp" "$@"; trap - EXIT

# Freestanding zero-UND Alien leaves for ext/ml/rt_dw_stream.c.
$(ML_DW_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_dw_stream_leaves.aln build/alien Makefile
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$(ML_RT_DIR)/kernels" ] || [ -L "$(<D)" ] || [ -L "$<" ] || [ ! -f "$<" ]; then echo "ERROR: symlinked or missing leaf source refused: $<" >&2; exit 1; fi; \
	if [ -L "$@" ] || [ -d "$@" ]; then echo "ERROR: symlinked or directory leaf object refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	tmp=$$(mktemp "$(ML_RT_BUILD)/.rt_dw_stream_leaves.XXXXXX"); trap 'rm -f -- "$$tmp"' EXIT; \
	build/alien --target "$(ML_LEAF_TARGET)" --lib --freestanding --hidden -O2 --caps ffi --verify-ir --lib-dir lib \
		--out-obj "$$tmp" --file "$<"; \
	if command -v nm >/dev/null 2>&1; then und=$$(nm -u "$$tmp"); if [ -n "$$und" ]; then echo "ERROR: undefined symbols in $@: $$und" >&2; exit 1; fi; else echo "[SKIP] nm not found; skipping UND symbol check for $@"; fi; \
	mv -f -- "$$tmp" "$@"; trap - EXIT

# Freestanding zero-UND Hopper SoC validation & TMA dispatch planning leaves for ext/ml/rt_cuda_hopper_soc.c.
$(ML_HSOC_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_hopper_soc_leaves.aln build/alien Makefile
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$(ML_RT_DIR)/kernels" ] || [ -L "$(<D)" ] || [ -L "$<" ] || [ ! -f "$<" ]; then echo "ERROR: symlinked or missing leaf source refused: $<" >&2; exit 1; fi; \
	if [ -L "$@" ] || [ -d "$@" ]; then echo "ERROR: symlinked or directory leaf object refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	tmp=$$(mktemp "$(ML_RT_BUILD)/.rt_hopper_soc_leaves.XXXXXX"); trap 'rm -f -- "$$tmp"' EXIT; \
	build/alien --target "$(ML_LEAF_TARGET)" --lib --freestanding --hidden -O2 --caps ffi --verify-ir --lib-dir lib \
		--out-obj "$$tmp" --file "$<"; \
	if command -v nm >/dev/null 2>&1; then und=$$(nm -u "$$tmp"); if [ -n "$$und" ]; then echo "ERROR: undefined symbols in $@: $$und" >&2; exit 1; fi; else echo "[SKIP] nm not found; skipping UND symbol check for $@"; fi; \
	mv -f -- "$$tmp" "$@"; trap - EXIT

# Both explicit --prelude and source-selected @fs-prelude groups use the same file.
ML_FS_PRELUDE = $(ML_RT_DIR)/kernels/rt_w3_common_leaves.aln

# Freestanding Typed Alien-S CUDA runtime leaves for ext/ml/rt_cuda_kernels.h.
$(ML_CK_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cuda_kernels_leaves.aln $(ML_FS_PRELUDE) $(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln build/alien-compiler build/alien build/alien-run build/alien-ir-verify Makefile
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$(ML_FS_PRELUDE)" ] || [ ! -f "$(ML_FS_PRELUDE)" ]; then echo "ERROR: symlinked or missing prelude refused" >&2; exit 1; fi; \
	if [ -L "$@" ]; then echo "ERROR: symlinked leaf object refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib \
		$(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln \
		--src $(ML_RT_DIR)/kernels/rt_core_mods/rt_cuda_kernels_leaves.aln \
		--quoted-def xa-ck-layout-src,xa-ck-util-src,xa-ck-str-src,xa-ck-hwcaps-src,xa-ck-ldcache-src,xa-ck-ptx-src,xa-ck-hash-src,xa-ck-ht-src,xa-ck-smem-src,xa-ck-launch-src,xa-ck-errtext-src,xa-ck-launch-err-src,xa-ck-half-src,xa-ck-strided-src,xa-ck-strided-err-src,xa-ck-vec-src \
		--visibility hidden --out $@ --alien build/alien --verifier build/alien-ir-verify

# Freestanding Typed Alien-S Transformer op leaves for ext/ml/rt_cuda_xform_ops.h.
$(ML_XF_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cuda_xform_leaves.aln $(ML_FS_PRELUDE) $(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln build/alien-compiler build/alien build/alien-run build/alien-ir-verify Makefile
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$(ML_FS_PRELUDE)" ] || [ ! -f "$(ML_FS_PRELUDE)" ]; then echo "ERROR: symlinked or missing prelude refused" >&2; exit 1; fi; \
	if [ -L "$@" ]; then echo "ERROR: symlinked leaf object refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib \
		$(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln \
		--src $(ML_RT_DIR)/kernels/rt_core_mods/rt_cuda_xform_leaves.aln \
		--quoted-def xa-xf-layout-src,xa-xf-util-src,xa-xf-geom-src,xa-xf-verb-src,xa-xf-arg-src,xa-xf-norm-src,xa-xf-norm-bwd-src,xa-xf-swiglu-src,xa-xf-elem-src,xa-xf-seq-a-src,xa-xf-seq-b-src,xa-xf-opt-attn-src,xa-xf-gemm-src \
		--visibility hidden --out $@ --alien build/alien --verifier build/alien-ir-verify

# Freestanding Typed Alien-S W2G leaves for rt_ffi_{shampoo,swish_ln,sm90a_wgmma}.h and rt_cuda_{moe,pretrain,awq_gptq}.h.
$(ML_W2G_FFI_LEAVES_O): $(ML_RT_DIR)/kernels/rt_w2g_ffi_leaves.aln $(ML_FS_PRELUDE) $(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln build/alien-compiler build/alien build/alien-run build/alien-ir-verify Makefile
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$(ML_FS_PRELUDE)" ] || [ ! -f "$(ML_FS_PRELUDE)" ]; then echo "ERROR: symlinked or missing prelude refused" >&2; exit 1; fi; \
	if [ -L "$@" ]; then echo "ERROR: symlinked leaf object refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib \
		$(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln \
		--src $(ML_RT_DIR)/kernels/rt_w2g_ffi_leaves.aln \
		--quoted-def xa-w2gf-layout-src,xa-w2gf-codec-src,xa-w2gf-common-src,xa-w2gf-shampoo-a-src,xa-w2gf-shampoo-b-src,xa-w2gf-wgmma-a-src,xa-w2gf-wgmma-b-src,xa-w2gf-swish-a-src,xa-w2gf-swish-b-src \
		--visibility hidden --out $@ --alien build/alien --verifier build/alien-ir-verify

$(ML_W2G_MOE_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w2g_moe_leaves.aln $(ML_FS_PRELUDE) $(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln build/alien-compiler build/alien build/alien-run build/alien-ir-verify Makefile
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$(ML_RT_DIR)/kernels" ] || [ -L "$$(dirname "$<")" ] || [ -L "$<" ] || [ ! -f "$<" ]; then echo "ERROR: symlinked or missing leaf source refused: $<" >&2; exit 1; fi; \
	if [ -L "$(ML_FS_PRELUDE)" ] || [ ! -f "$(ML_FS_PRELUDE)" ]; then echo "ERROR: symlinked or missing prelude refused" >&2; exit 1; fi; \
	if [ -L "$@" ]; then echo "ERROR: symlinked leaf object refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib \
		$(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln \
		--src "$<" \
		--quoted-def xa-w2gm-layout-src,xa-w2gm-core-a-src,xa-w2gm-core-b-src,xa-w2gm-batch-src,xa-w2gm-ep-src \
		--visibility hidden --out "$@" --alien build/alien --verifier build/alien-ir-verify

$(ML_W2G_PT_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w2g_pretrain_leaves.aln $(ML_FS_PRELUDE) $(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln build/alien-compiler build/alien build/alien-run build/alien-ir-verify Makefile
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$(ML_RT_DIR)/kernels" ] || [ -L "$$(dirname "$<")" ] || [ -L "$<" ] || [ ! -f "$<" ]; then echo "ERROR: symlinked or missing leaf source refused: $<" >&2; exit 1; fi; \
	if [ -L "$(ML_FS_PRELUDE)" ] || [ ! -f "$(ML_FS_PRELUDE)" ]; then echo "ERROR: symlinked or missing prelude refused" >&2; exit 1; fi; \
	if [ -L "$@" ]; then echo "ERROR: symlinked leaf object refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib \
		$(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln \
		--src "$<" \
		--quoted-def xa-w2gp-layout-src,xa-w2gp-core-src,xa-w2gp-gemm-src,xa-w2gp-norm-src,xa-w2gp-misc-src,xa-w2gp-rope-src,xa-w2gp-emb-src \
		--visibility hidden --out "$@" --alien build/alien --verifier build/alien-ir-verify

$(ML_W2G_AWQ_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_w2g_awq_leaves.aln $(ML_FS_PRELUDE) $(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln build/alien-compiler build/alien build/alien-run build/alien-ir-verify Makefile
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$(ML_RT_DIR)/kernels" ] || [ -L "$$(dirname "$<")" ] || [ -L "$<" ] || [ ! -f "$<" ]; then echo "ERROR: symlinked or missing leaf source refused: $<" >&2; exit 1; fi; \
	if [ -L "$(ML_FS_PRELUDE)" ] || [ ! -f "$(ML_FS_PRELUDE)" ]; then echo "ERROR: symlinked or missing prelude refused" >&2; exit 1; fi; \
	if [ -L "$@" ]; then echo "ERROR: symlinked leaf object refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib \
		$(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln \
		--src $(ML_RT_DIR)/kernels/rt_tail_mods/rt_w2g_awq_leaves.aln \
		--quoted-def xa-w2ga-layout-src,xa-w2ga-codec-src,xa-w2ga-sym-src,xa-w2ga-util-src,xa-w2ga-ops-a-src,xa-w2ga-ops-b-src,xa-w2ga-ops-c-src,xa-w2ga-st-src \
		--visibility hidden --out $@ --alien build/alien --verifier build/alien-ir-verify

# Content-verified Wave 2 leaf .o integrity: detect tampered .o bytes even with restored mtime (touch -r). A W1C plain leaf
# (ML_PLAIN_LEAVES_OBJS) and the Vulkan dispatch leaf must also record the current ML_LEAF_TARGET in sidecar field 3
# (the dispatch stamp adds MACOS_MINOS on Darwin). A non-regular object or sidecar is
# never opened (a FIFO cannot stall parsing); it just counts as tampered.
.PHONY: ml-w2-force
ml-w2-force:

ML_W2_TAMPERED_OBJS := $(strip $(shell for o in $(ML_VK_DISP_LEAVES_O) $(ML_W2_LEAVES_OBJS) $(ML_W3_LEAVES_OBJS) $(ML_W4_LEAVES_OBJS); do \
	[ -e "$$o" ] || continue; \
	chk='if [ -L "$$1" ] || [ ! -f "$$1" ] || [ -L "$$1.sha256" ] || [ ! -f "$$1.sha256" ]; then exit 1; fi; want=$$(cut -s -d: -f2 < "$$1.sha256" 2>/dev/null); line=$$(if command -v sha256sum >/dev/null 2>&1; then sha256sum -- "$$1" 2>/dev/null; else shasum -a 256 -- "$$1" 2>/dev/null; fi); got=$${line%%[[:space:]]*}; [ -n "$$want" ] && [ "$$want" = "$$got" ] && { [ -z "$${2+x}" ] || [ "$$(cut -s -d: -f3 < "$$1.sha256")" = "$$2" ]; }'; \
	case "$$o" in ("$(ML_VK_DISP_LEAVES_O)") set -- "$$o" "$(ML_VK_DISP_STAMP)";; (*) case " $(ML_PLAIN_LEAVES_OBJS) " in (*" $$o "*) set -- "$$o" "$(ML_LEAF_TARGET)";; (*) set -- "$$o";; esac;; esac; \
	if command -v flock >/dev/null 2>&1; then \
		if [ -L "$$o.lock" ] || ( [ -e "$$o.lock" ] && [ ! -f "$$o.lock" ] ); then printf '%s ' "$$o"; continue; fi; \
		flock -s "$$o.lock" sh -c "$$chk" w4chk "$$@" || printf '%s ' "$$o"; \
	else \
		sh -c "$$chk" w4chk "$$@" || printf '%s ' "$$o"; \
	fi; \
done))
ifneq ($(ML_W2_TAMPERED_OBJS),)
$(ML_CK_LEAVES_O): $(if $(filter $(ML_CK_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_XF_LEAVES_O): $(if $(filter $(ML_XF_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W2G_FFI_LEAVES_O): $(if $(filter $(ML_W2G_FFI_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W2G_MOE_LEAVES_O): $(if $(filter $(ML_W2G_MOE_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W2G_PT_LEAVES_O): $(if $(filter $(ML_W2G_PT_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W2G_AWQ_LEAVES_O): $(if $(filter $(ML_W2G_AWQ_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_VD_LEAVES_O): $(if $(filter $(ML_VD_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_JAG_LEAVES_O): $(if $(filter $(ML_JAG_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_DN_LEAVES_O): $(if $(filter $(ML_DN_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_NV_LEAVES_O): $(if $(filter $(ML_NV_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_TTS_LEAVES_O): $(if $(filter $(ML_TTS_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_FLX_LEAVES_O): $(if $(filter $(ML_FLX_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_VIT_LEAVES_O): $(if $(filter $(ML_VIT_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_QS_LEAVES_O): $(if $(filter $(ML_QS_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_CMN_LEAVES_O): $(if $(filter $(ML_CMN_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_DIST_LEAVES_O): $(if $(filter $(ML_DIST_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_DMA_LEAVES_O): $(if $(filter $(ML_DMA_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_DG_LEAVES_O): $(if $(filter $(ML_DG_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W5A_CP_LEAVES_O): $(if $(filter $(ML_W5A_CP_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W5A_LD_LEAVES_O): $(if $(filter $(ML_W5A_LD_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W5A_MD_LEAVES_O): $(if $(filter $(ML_W5A_MD_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_GEMM_LEAVES_O): $(if $(filter $(ML_GEMM_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_NEON_LEAVES_O): $(if $(filter $(ML_NEON_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_QD_LEAVES_O): $(if $(filter $(ML_QD_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_QDL_LEAVES_O): $(if $(filter $(ML_QDL_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_PW_LEAVES_O): $(if $(filter $(ML_PW_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_CE_LEAVES_O): $(if $(filter $(ML_CE_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W7_DL_LEAVES_O): $(if $(filter $(ML_W7_DL_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W7_FP_LEAVES_O): $(if $(filter $(ML_W7_FP_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W7_IN_LEAVES_O): $(if $(filter $(ML_W7_IN_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_ST_BULKIO_LEAVES_O): $(if $(filter $(ML_ST_BULKIO_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_CB_LEAVES_O): $(if $(filter $(ML_CB_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_LT_LEAVES_O): $(if $(filter $(ML_LT_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_FP8_LEAVES_O): $(if $(filter $(ML_FP8_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_FP4_LEAVES_O): $(if $(filter $(ML_FP4_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_HR8_LEAVES_O): $(if $(filter $(ML_HR8_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_OS_LEAVES_O): $(if $(filter $(ML_OS_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_P2P_LEAVES_O): $(if $(filter $(ML_P2P_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_STM_LEAVES_O): $(if $(filter $(ML_STM_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_L3TP_LEAVES_O): $(if $(filter $(ML_L3TP_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_EP8_LEAVES_O): $(if $(filter $(ML_EP8_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_SK_LEAVES_O): $(if $(filter $(ML_SK_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W4A_CG_LEAVES_O): $(if $(filter $(ML_W4A_CG_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W4A_FA_LEAVES_O): $(if $(filter $(ML_W4A_FA_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W4A_SH_LEAVES_O): $(if $(filter $(ML_W4A_SH_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W4A_MX_LEAVES_O): $(if $(filter $(ML_W4A_MX_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W4A_CGP_LEAVES_O): $(if $(filter $(ML_W4A_CGP_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W4B_SMP_LEAVES_O): $(if $(filter $(ML_W4B_SMP_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W4B_ANN_LEAVES_O): $(if $(filter $(ML_W4B_ANN_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W4B_WH_LEAVES_O): $(if $(filter $(ML_W4B_WH_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W4B_W8A8_LEAVES_O): $(if $(filter $(ML_W4B_W8A8_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W4B_L3_LEAVES_O): $(if $(filter $(ML_W4B_L3_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W4B_HSTU_LEAVES_O): $(if $(filter $(ML_W4B_HSTU_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W4C_MLA_LEAVES_O): $(if $(filter $(ML_W4C_MLA_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W4C_OMNI_LEAVES_O): $(if $(filter $(ML_W4C_OMNI_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W4C_MIG_LEAVES_O): $(if $(filter $(ML_W4C_MIG_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_W4C_Q3_LEAVES_O): $(if $(filter $(ML_W4C_Q3_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_OPS_PLAN_LEAVES_O): $(if $(filter $(ML_OPS_PLAN_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
$(ML_VK_DISP_LEAVES_O): $(if $(filter $(ML_VK_DISP_LEAVES_O),$(ML_W2_TAMPERED_OBJS)),ml-w2-force)
endif

ML_SPACE := $(empty) $(empty)
ML_COMMA := ,
ML_W4_LEAF_MINOS_ARGS := $(if $(DARWIN_HOST),--minos $(MACOS_MINOS),)
ML_W4_LEAF_COMP_DEPS := $(wildcard build/alien-compiler build/xa_stage2)
ML_FS_LEAF_DEPS = $(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln $(ML_FS_PRELUDE) build/alien-compiler build/alien build/alien-run build/alien-ir-verify $(ML_RT_PACK_MODE) Makefile
define ML_BUILD_FS_LEAF_CMD
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$(ML_RT_DIR)/kernels" ] || [ -L "$$(dirname "$<")" ] || [ -L "$<" ] || [ ! -f "$<" ]; then echo "ERROR: symlinked or missing leaf source refused: $<" >&2; exit 1; fi; \
	if [ -L "$(ML_FS_PRELUDE)" ] || [ ! -f "$(ML_FS_PRELUDE)" ]; then echo "ERROR: symlinked or missing prelude refused" >&2; exit 1; fi; \
	if [ -L "$@" ] || [ -d "$@" ]; then echo "ERROR: symlinked or directory leaf object refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib \
		$(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln \
		--src "$<" --quoted-def $(subst $(ML_SPACE),$(ML_COMMA),$(strip $(1))) --visibility hidden --cache $(2) \
		$(if $(DARWIN_HOST),--platform macos --minos $(MACOS_MINOS),) \
		--out "$@" --alien build/alien --compiler build/alien-compiler --verifier build/alien-ir-verify; \
	touch -c -h -- "$@"
endef

# Freestanding Typed Alien-S Wave 1B leaves (GEMM/WPack, NEON, QDecode, QDecode-Loop, PathGuard/FP8, AsyncCkpt/RecSys).
$(ML_GEMM_LEAVES_O): $(ML_RT_DIR)/kernels/rt_gemm_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_NEON_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_neon_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_QD_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_qdecode_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_QDL_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_qdecode_loop_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_PW_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_path_wire_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_CE_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_ckpt_e2e_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

# Freestanding Typed Alien-S Wave 7-DLPack-FeatPrep leaves (DLPack, FeatPrep, Interact).
$(ML_W7_DL_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w7_dlpack_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W7_FP_LEAVES_O): $(ML_RT_DIR)/kernels/rt_w7_featprep_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W7_IN_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w7_interact_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

# Freestanding Typed Alien-S W2E leaves (Video DiT, Jagged Attention, DeltaNet).
$(ML_VD_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_video_dit_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-vd-layout-src xa-vd-util-src xa-vd-gif-mc-src xa-vd-gif-mc-b-src xa-vd-gif-lut-src xa-vd-gif-enc-src xa-vd-blit-src xa-vd-dit-a-src xa-vd-dit-b-src xa-vd-vae-a-src xa-vd-vae-b-src xa-vd-vae-c-src)
$(ML_JAG_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_jagged_attn_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-jag-layout-src xa-jag-util-a-src xa-jag-util-b-src xa-jag-core-a-src xa-jag-core-b-src xa-jag-verbs-a-src xa-jag-verbs-b-src xa-jag-verbs-c-src)
$(ML_DN_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_deltanet_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-dn-layout-src xa-dn-util-src xa-dn-core-a-src xa-dn-core-b-src xa-dn-attn-a-src xa-dn-attn-b-src xa-dn-moe-a-src xa-dn-moe-b-src xa-dn-entry-src)

# Freestanding Typed Alien-S W2F leaves (NVFP4, TTS, FLUX, ViT-Fused, Quant-Suite).
$(ML_NV_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_nvfp4_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-nv-layout-src xa-nv-util-src xa-nv-quant-ops-src xa-nv-g4-elem-src xa-nv-g4-elem-b-src xa-nv-g4-attn-src)
$(ML_TTS_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_tts_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-tts-layout-src xa-tts-util-src xa-tts-util-b-src xa-tts-mega-src xa-tts-mega-b-src xa-tts-dec-ops-src xa-tts-prefill-src xa-tts-codec-ops-src xa-tts-codec-b-src)
$(ML_FLX_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_flux_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-flx-layout-src xa-flx-util-src xa-flx-cache-ops-src xa-flx-mmdit-src xa-flx-mmdit-b-src xa-flx-vae-src xa-flx-vae-b-src)
$(ML_VIT_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_vit_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-vit-layout-src xa-vit-util-src xa-vit-cache-src xa-vit-adamw-src xa-vit-ops-src xa-vit-ops-b-src)
$(ML_QS_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_quant_suite_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-qs-layout-src xa-qs-util-src xa-qs-ops-a-src xa-qs-ops-b-src)

# Freestanding Typed Alien-S W2H leaves (rt_common, rt_dist, rt_dist_shm_dma, rt_dist_graph).
$(ML_CMN_LEAVES_O): $(ML_RT_DIR)/kernels/rt_common_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-cmn-layout-src xa-cmn-core-src xa-cmn-parse-src xa-cmn-fp16-src xa-cmn-lowp-src xa-cmn-crc-png-src xa-cmn-sha-k-src xa-cmn-sha-ops-src xa-cmn-pool-src)
$(ML_DIST_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_dist_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-dist-layout-src xa-dist-core-src xa-dist-ring-src xa-dist-fault-src xa-dist-wire-src xa-dist-plan-src xa-dist-plan-b-src)
$(ML_DMA_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_dist_shm_dma_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-dma-layout-src xa-dma-geom-src xa-dma-sched-src xa-dma-verify-src xa-dma-ops-src)
$(ML_DG_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_dist_graph_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-dg-layout-src xa-dg-hash-src xa-dg-policy-a-src xa-dg-policy-b-src)
# Validate warm hits and explicit leaf requests too, without forcing a rebuild of a fresh object.
.PHONY: ml-check-c1-paths
ml-check-c1-paths:
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); $(ML_CHECK_C1_LEAF_SRCS_SH); \
	o="$(ML_C1_VK_MTL_LEAVES_O)"; \
	if [ -L "$$o" ] || { [ -e "$$o" ] && [ ! -f "$$o" ]; }; then \
		echo "ERROR: symlinked or non-regular leaf object refused: $$o" >&2; exit 1; \
	fi

# Freestanding Typed Alien-S Metal leaves for ext/ml/rt_metal_ops.m (Vulkan leaves: vulkan_spirv_leaves.aln), staged and
# atomically published by build_fs_leaf_obj.aln, which refuses non-regular destinations itself.
$(ML_C1_VK_MTL_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_vk_metal_leaves.aln $(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln build/alien build/alien-compiler build/alien-run build/alien-ir-verify Makefile | ml-check-c1-paths
	@set -eu; mkdir -p $(ML_RT_BUILD); \
	$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib \
		$(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln \
		--src $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_vk_metal_leaves.aln --quoted-def auto --visibility hidden \
		$(if $(DARWIN_HOST),--platform macos --minos $(MACOS_MINOS),) \
		--out $@ --alien build/alien --compiler build/alien-compiler --verifier build/alien-ir-verify

# Freestanding Typed Alien-S W5A leaves (rt_cuda_moe_w4_tc, q3_bf16_dispatch, rt_ffi_dist, rt_cuda_fsdp_overlap, rt_metal_ops, rt_ffi_dw).
$(ML_W5A_CP_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/w5a_cuda_plan_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w5a-cuda-plan-leaves-src)
$(ML_W5A_LD_LEAVES_O): $(ML_RT_DIR)/kernels/w5a_llama3_dist_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w5a-llama3-dist-leaves-src)
$(ML_W5A_MD_LEAVES_O): $(ML_RT_DIR)/kernels/w5a_metal_dw_recsys_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w5a-metal-dw-recsys-leaves-src)

# Freestanding Typed Alien-S Wave 4 Batch 1 leaves (15 modules, 92 hidden globals, --strict-unpriv, 0 UND).
$(ML_W4A_CG_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cuda_graph_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-cg-layout-src xa-cg-core-src xa-cg-state-src)
$(ML_W4A_FA_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cuda_flash_attn_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-fa-layout-src xa-fa-core-src xa-fa-validate-src xa-fa-plan-src xa-fa-cap-src)
$(ML_W4A_SH_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cuda_shampoo_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-sh-layout-src xa-sh-codec-src xa-sh-valid-src xa-sh-plan-src)
$(ML_W4A_MX_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cuda_mxfp4_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-mx-layout-src xa-mx-core-src xa-mx-tm-src xa-mx-plan-a-src xa-mx-plan-b-src xa-mx-plan-c-src xa-mx-plan-d-src)
$(ML_W4A_CGP_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cuda_cg_patch_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-cgp-layout-src xa-cgp-math-src xa-cgp-sort-src xa-cgp-tree-src xa-cgp-query-src xa-cgp-index-src)
$(ML_W4B_SMP_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_sampling_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w4b-sampling-leaves-src)
$(ML_W4B_ANN_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_ann_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w4b-ann-leaves-src)
$(ML_W4B_WH_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_whisper_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w4b-whisper-leaves-src)
$(ML_W4B_W8A8_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8a8_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w4b-w8a8-leaves-src)
$(ML_W4B_L3_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_llama3_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w4b-llama3-leaves-src)
$(ML_W4B_HSTU_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_hstu_prefix_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w4b-hstu-prefix-leaves-src)
$(ML_W4C_MLA_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w4c_mla_serve_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w4c-mla-serve-leaves-src)
$(ML_W4C_OMNI_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_w4c_omni_mamba2_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w4c-omni-mamba2-leaves-src xa-w4c-om-frame-src)
$(ML_W4C_MIG_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_w4c_mig_recsysv2_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w4c-mig-recsysv2-leaves-src)
$(ML_W4C_Q3_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w4c_qwen3_dcn_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w4c-qwen3-dcn-leaves-src)

# Freestanding Typed Alien-S Wave 3 (W3A/W3B/W3C/W3D) hidden-visibility leaf modules.
ML_W3_LEAF_DEPS = $(ML_FS_LEAF_DEPS)
define ML_BUILD_W3_LEAF_CMD
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$(ML_RT_DIR)/kernels" ] || [ -L "$$(dirname "$<")" ] || [ -L "$<" ] || [ ! -f "$<" ]; then echo "ERROR: symlinked or missing leaf source refused: $<" >&2; exit 1; fi; \
	if [ -L "$(ML_FS_PRELUDE)" ] || [ ! -f "$(ML_FS_PRELUDE)" ]; then echo "ERROR: symlinked or missing prelude refused" >&2; exit 1; fi; \
	if [ -L "$@" ] || [ -d "$@" ]; then echo "ERROR: symlinked or directory leaf object refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib \
		$(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln --visibility hidden --cache $(2) \
		$(if $(DARWIN_HOST),--platform macos --minos $(MACOS_MINOS),) \
		--prelude $(ML_FS_PRELUDE) \
		--src "$<" --quoted-def $(subst $(ML_SPACE),$(ML_COMMA),$(strip $(1))) \
		--out "$@" --alien build/alien --compiler build/alien-compiler --verifier build/alien-ir-verify; \
	touch -c -h -- "$@"
endef

$(ML_ST_BULKIO_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_st_bulkio_leaves.aln $(ML_W3_LEAF_DEPS) \
	$(ML_RT_DIR)/kernels/rt_cuda_mods/rt_safetensors_parse_leaves.aln $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_safetensors_leaves.aln \
	$(ML_RT_DIR)/kernels/rt_core_mods/rt_bulk_io_leaves.aln
	$(call ML_BUILD_W3_LEAF_CMD,w3a)
$(ML_CB_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cublas_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,xa-cb-layout-src xa-cb-core-src)
$(ML_LT_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cublaslt_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,auto)
$(ML_FP8_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cublaslt_fp8_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,xa-fp8-layout-src xa-fp8-util-src xa-fp8-plan-src xa-fp8-tune-src)
$(ML_FP4_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cublaslt_fp4_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,xa-fp4-layout-src xa-fp4-core-src xa-fp4-plan-src)
$(ML_HR8_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_dist_hostred_8gpu_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,xa-w3-parse-i64-src xa-hr8-layout-src xa-hr-core-src xa-s8-util-src xa-s8-ops-src xa-s8-moe-src)
$(ML_OS_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_dist_oneshot_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,xa-w3-parse-i64-src xa-os-layout-src xa-os-cfg-src xa-os-setup-src xa-os-sched-src)
$(ML_P2P_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_nccl_p2p_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,xa-p2p-layout-src xa-p2p-core-src xa-p2p-ar-src xa-p2p-comm-src)
$(ML_STM_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_streams_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,xa-stm-layout-src xa-stm-core-src xa-stm-dag-src xa-stm-coll-src)
$(ML_L3TP_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_llama3_tp4_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,xa-l3tp-layout-src xa-l3tp-core-src xa-l3tp-io-src xa-l3tp-plan-src)
$(ML_EP8_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_ep8_train_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,xa-ep8-layout-src xa-ep8-util-src xa-ep8-ops-src xa-ep8-sched-src)
$(ML_SK_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_skinny_gemm_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,xa-sk-layout-src xa-sk-util-src xa-sk-plan-src xa-sk-cache-src)

# Freestanding Typed Alien-S Wave 7C leaves (CPU PR #1 ops + iSTFT).
$(ML_W7C_PR1_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cpu_pr1_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,auto,--allow-fp-simd)
$(ML_W7C_ISTFT_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cpu_pr1_istft_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,auto,--allow-fp-simd)

# Freestanding Typed Alien-S Wave 9B leaves (CUDA KV quant + KV xfer, 21 hidden kv_as_* symbols, standalone).
$(ML_W9B_CUDA_KV_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cuda_kv_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

# Freestanding Typed Alien-S Wave 9A leaves (CPU BF16 planning/sharding/bit-scan, 15 hidden bf16ffi_as_* symbols, standalone).
$(ML_W9A_CPU_BF16_FFI_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cpu_bf16_ffi_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

$(ML_CPU_BF16_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cpu_bf16_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto,--allow-fp-simd)

.PHONY: ml-c9e-leaves
ml-c9e-leaves: $(ML_C9E_LEAVES_OBJS)
$(ML_C9E_LEAVES_O): $(ML_RT_DIR)/kernels/rt_c9e_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

# Freestanding Typed Alien-S Vulkan job dispatch (hidden, extern-c adapter imports, verified IR). It gets the
# same protection as the W1C plain leaf below: the object is staged in a private mktemp file, and its
# plain:<sha256>:<target>: sidecar and the object are published under an exclusive flock on $@.lock.
# ML_W2_TAMPERED_OBJS reads both under a shared lock, so flipped bytes or an ML_LEAF_TARGET switch force a
# rebuild, and ML_W4_VERIFY_SH refuses a tampered object when a link consumes it.
$(ML_VK_DISP_LEAVES_O): $(ML_RT_DIR)/kernels/rt_vulkan_dispatch.als $(ML_RT_DIR)/kernels/build_vulkan_dispatch.aln lib/ml/vulkan_dispatch_build.aln build/alien build/alien-run $(ML_RT_PACK_MODE) Makefile
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$(ML_RT_DIR)/kernels" ] || [ -L "$<" ] || [ ! -f "$<" ]; then echo "ERROR: symlinked or missing leaf source refused: $<" >&2; exit 1; fi; \
	if [ -L "$@" ] || [ -d "$@" ] || [ -L "$@.sha256" ] || [ -d "$@.sha256" ]; then echo "ERROR: symlinked or directory leaf object refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	tmp=$$(mktemp "$(ML_RT_BUILD)/.rt_vulkan_dispatch.XXXXXX"); side=$$(mktemp "$(ML_RT_BUILD)/.rt_vulkan_dispatch.sha.XXXXXX"); trap 'rm -f -- "$$tmp" "$$side"' EXIT; \
	$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib \
		$(ML_RT_DIR)/kernels/build_vulkan_dispatch.aln --alien build/alien \
		--src $(ML_RT_DIR)/kernels/rt_vulkan_dispatch.als --out "$$tmp" --target "$(ML_LEAF_TARGET)" \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),) >/dev/null; \
	line=$$(if command -v sha256sum >/dev/null 2>&1; then sha256sum -- "$$tmp"; else shasum -a 256 -- "$$tmp"; fi); \
	printf 'plain:%s:%s:\n' "$${line%%[[:space:]]*}" "$(ML_VK_DISP_STAMP)" > "$$side"; chmod 0644 "$$side"; \
	if command -v flock >/dev/null 2>&1; then \
		if [ -L "$@.lock" ] || ( [ -e "$@.lock" ] && [ ! -f "$@.lock" ] ); then echo "ERROR: symlinked or non-regular leaf lock: $@.lock" >&2; exit 1; fi; \
		flock -x "$@.lock" sh -eu -c '$(ML_PUBLISH_PAIR_SH)' publish "$$tmp" "$$side" "$@"; \
	else \
		sh -eu -c '$(ML_PUBLISH_PAIR_SH)' publish "$$tmp" "$$side" "$@"; \
	fi; \
	trap - EXIT

# Freestanding Typed Alien-S Wave C7C leaves (Vulkan ops + dispatch, 17 hidden vkops_* symbols, standalone).
$(ML_C7C_VK_OPS_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_vulkan_ops_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

# Freestanding Typed Alien-S Wave W6-Plan leaves (ext/ml/rt_plan.h, 66 hidden globals, --strict-unpriv, 0 UND).
$(ML_W6_PLAN_PARSE_LEAVES_O): $(ML_RT_DIR)/kernels/rt_plan_leaves_parse.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w6p-layout-src xa-w6p-prim-src xa-w6p-hdr-src xa-w6p-fused-src xa-w6p-ops-a-src xa-w6p-ops-b-src xa-w6p-ops-c-src)
$(ML_W6_PLAN_GRAPH_LEAVES_O): $(ML_RT_DIR)/kernels/rt_plan_leaves_graph.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w6g-layout-src xa-w6g-arena-src xa-w6g-segtree-src)
$(ML_W6_PLAN_VALID_LEAVES_O): $(ML_RT_DIR)/kernels/rt_plan_leaves_valid.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w6v-layout-src xa-w6v-alias-src xa-w6v-adamw-src xa-w6v-plan-src)
$(ML_W6_PLAN_EXEC_LEAVES_O): $(ML_RT_DIR)/kernels/rt_plan_leaves_exec.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w6e-layout-src xa-w6e-exec-src xa-w6e-ops-src xa-w6e-plan-src)
# Freestanding Typed Alien-S Wave 8A leaves (rt_cublas.h, rt_cublaslt.h, rt_cublaslt_fp8.h, rt_cublaslt_fp4.h).
$(ML_W8A_CUBLAS_A_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8a_cublas_leaves_a.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w8a-a-layout-src xa-w8a-a-cb-src xa-w8a-a-lease-util-src xa-w8a-a-lease-reap-src xa-w8a-a-lease-claim-src xa-w8a-a-lease-misc-src)
$(ML_W8A_CUBLAS_B_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8a_cublas_leaves_b.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w8a-b-layout-src xa-w8a-b-heur-a-src xa-w8a-b-heur-b-src xa-w8a-b-heur-c-src xa-w8a-b-fam-src xa-w8a-b-verb-src)
$(ML_W8A_CUBLAS_C_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8a_cublas_leaves_c.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w8a-c-layout-src xa-w8a-c-fp8-util-src xa-w8a-c-fp8-pool-src xa-w8a-c-fp8-ws-src xa-w8a-c-fp8-desc-a-src xa-w8a-c-fp8-desc-b-src xa-w8a-c-fp4-a-src xa-w8a-c-fp4-b-src)
# Multi-tensor Muon plan leaves (validation, blob/table sizing, launch list, CPU step; --allow-fp-simd).
$(ML_W6_PLAN_MULTI_LEAVES_O): $(ML_RT_DIR)/kernels/rt_plan_multi_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-pml-muon-src xa-pml-port-src,--allow-fp-simd)

# Freestanding Typed Alien-S Wave 7-CPU-Fused leaves (ext/ml/rt_cpu_fused_{ops,verbs}.h, 53 hidden globals, --strict-unpriv, 0 UND).
$(ML_W7_CF_CORE_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w7_cpufused_core_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W7_CF_WPACK_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w7_cpufused_wpack_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W7_CF_LLAMA_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w7_cpufused_llama_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W7_CF_VERBS_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w7_cpufused_verbs_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

# Freestanding Typed Alien-S Wave 7-PostPTX-CUDA leaves (rt_cuda_elastic_tbe, rt_cuda_optim, rt_cuda_plan_ops, 66 hidden globals, --strict-unpriv, 0 UND).
$(ML_W7_ETBE_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w7_etbe_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W7_OPTIM_LEAVES_O): $(ML_RT_DIR)/kernels/rt_w7_optim_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W7_PLANOPS_LEAVES_O): $(ML_RT_DIR)/kernels/rt_w7_planops_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

# Freestanding Typed Alien-S Wave 7-RT daemon leaf modules (wire, compute, batch/multi, RPC; 67 hidden globals, --strict-unpriv, 0 UND).
$(ML_W7_RT_WIRE_LEAVES_O): $(ML_RT_DIR)/kernels/rt_daemon_leaves_wire.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W7_RT_COMPUTE_LEAVES_O): $(ML_RT_DIR)/kernels/rt_daemon_leaves_compute.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W7_RT_BATCH_LEAVES_O): $(ML_RT_DIR)/kernels/rt_daemon_leaves_batch.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W7_RT_RPC_LEAVES_O): $(ML_RT_DIR)/kernels/rt_daemon_leaves_rpc.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

# Freestanding Typed Alien-S Wave 7-TBE-ANN leaves (rt_tbe_ops.h, rt_ann_ops.h; hidden globals, --strict-unpriv, 0 UND).
$(ML_TBE_CPU_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_tbe_cpu_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto,--allow-fp-simd)
$(ML_W7_TBE_A_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w7_tbe_leaves_a.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W7_TBE_B_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w7_tbe_leaves_b.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W7_ANN_A_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_w7_ann_leaves_a.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_ANN_OPS_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_ann_ops_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto,--allow-fp-simd)
$(ML_W7_ANN_B_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_w7_ann_leaves_b.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

# Freestanding Typed Alien-S Wave 9C leaves (rt_cuda_{hstu_fast,tbe_fast,recsys,topk_fast}.h, 13 hidden globals).
$(ML_W9C_CUDA_RECSYS_FAST_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_cuda_recsys_fast_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

# Freestanding Typed Alien-S Wave 8B leaves (rt_cuda_kernels.h / rt_cuda_streams.h / rt_cuda_graph.h, 38 hidden globals, --strict-unpriv, 0 UND).
$(ML_W8B_A_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8b_cuda_core_leaves_a.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w8b-ck-layout-src xa-w8b-ck-prim-src xa-w8b-ck-hwcaps-src xa-w8b-ck-path-a-src xa-w8b-ck-path-b-src xa-w8b-ck-dir-a-src xa-w8b-ck-dir-b-src xa-w8b-ck-life-src xa-w8b-ck-life-b-src xa-w8b-ck-pool-a-src xa-w8b-ck-pool-b-src xa-w8b-ck-cache-src xa-w8b-ck-kslot-a-src xa-w8b-ck-kslot-b-src xa-w8b-ck-launch-a-src xa-w8b-ck-launch-b-src)
$(ML_W8B_B_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8b_cuda_core_leaves_b.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w8b-stm-layout-src xa-w8b-stm-prim-src xa-w8b-stm-pool-src xa-w8b-stm-shut-src xa-w8b-stm-coll-src xa-w8b-stm-disp-src)
$(ML_W8B_C_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8b_cuda_core_leaves_c.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w8b-cg-layout-src xa-w8b-cg-table-src xa-w8b-cg-life-src)

# Freestanding Typed Alien-S Wave 8C distributed-suite leaves (44 hidden globals, --strict-unpriv, 0 UND, 0 relocs).
$(ML_W8C_DIST_A_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8c_dist_leaves_a.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,auto)
$(ML_W8C_DIST_B_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_w8c_dist_leaves_b.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,auto)
$(ML_W8C_DIST_C_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8c_dist_leaves_c.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,auto)
# Freestanding Typed Alien-S Wave 9D leaves (rt_dist_fast.h + rt_nccl_opt.h + rt_cuda_grammar.h + rt_cuda_llama3_pp.h).
$(ML_DIST_LLM_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_dist_llm_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
# Freestanding Typed Alien-S Wave 10A Pass-2 rt_plan.h leaves (22 hidden globals, --strict-unpriv, 0 UND, 0 relocs).
$(ML_W10A_PLAN_P2_A_LEAVES_O): $(ML_RT_DIR)/kernels/rt_w10a_plan_p2_leaves_a.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W10A_PLAN_P2_B_LEAVES_O): $(ML_RT_DIR)/kernels/rt_w10a_plan_p2_leaves_b.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W10A_PLAN_P2_C_LEAVES_O): $(ML_RT_DIR)/kernels/rt_w10a_plan_p2_leaves_c.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
# Freestanding Typed Alien-S Wave 10C leaves (rt_cuda_optim_guard.h + rt_cuda_interact_bmm.h + rt_cuda_kimi_fp8.h; 29 hidden globals).
$(ML_W10C_A_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_w10c_cuda_attn_opt_leaves_a.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto,--allow-fp-simd)
$(ML_W10C_B_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_w10c_cuda_attn_opt_leaves_b.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W10C_C_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_w10c_cuda_attn_opt_leaves_c.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
# Freestanding Typed Alien-S Wave 10D leaves (rt_cuda_shampoo.h + rt_cuda_cg_patch.h, 12 hidden globals, 0 UND, 0 relocs).
$(ML_W10D_SH_CG_A_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_w10d_cuda_shampoo_cg_leaves_a.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto,--allow-fp-simd)
$(ML_W10D_SH_CG_B_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_w10d_cuda_shampoo_cg_leaves_b.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
# Freestanding Typed Alien-S Wave 10B leaves (rt_path_guard.h + rt_ptx_codec.h + rt_cuda_cluster_migrate.h + rt_cuda_recsys_v2.h).
$(ML_W10B_A_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_w10b_path_cluster_leaves_a.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,auto)
$(ML_W10B_B_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_w10b_path_cluster_leaves_b.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,auto)
$(ML_W10B_C_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_w10b_path_cluster_leaves_c.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,auto)

# Freestanding Typed Alien-S Wave 8F leaves (Shampoo/SwishLN/Skinny-GEMM/Pretrain/AWQ-GPTQ, 42 hidden globals).
$(ML_W8F_A_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8f_shampoo_pretrain_leaves_a.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W8F_B_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8f_shampoo_pretrain_leaves_b.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W8F_C_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8f_shampoo_pretrain_leaves_c.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

# Freestanding Typed Alien-S Wave 8E leaves (safetensors, bulk_io, async_ckpt, xform_ops, moe; 37 hidden globals, --strict-unpriv, 0 UND).
$(ML_W8E_IO_CKPT_A_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8e_io_ckpt_leaves_a.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w8ea-layout-src xa-w8ea-util-src xa-w8ea-st1-src xa-w8ea-st1b-src xa-w8ea-st2-src xa-w8ea-st3-src xa-w8ea-st4-src xa-w8ea-st5-src xa-w8ea-ck1-src xa-w8ea-ck2-src xa-w8ea-ck2b-src xa-w8ea-ck3-src)
$(ML_W8E_IO_CKPT_B_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8e_io_ckpt_leaves_b.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w8eb-layout-src xa-w8eb-pool1-src xa-w8eb-pool2-src xa-w8eb-sched1-src xa-w8eb-sched2-src)
$(ML_W8E_IO_CKPT_C_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8e_io_ckpt_leaves_c.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w8ec-layout1-src xa-w8ec-layout2-src xa-w8ec-xf1-src xa-w8ec-xf2-src xa-w8ec-xf3-src xa-w8ec-xf3b-src xa-w8ec-xf4-src xa-w8ec-xf5-src xa-w8ec-xf6-src xa-w8ec-moe1-src xa-w8ec-moe2-src xa-w8ec-moe3-src)

# Freestanding Typed Alien-S Wave C7A leaves (alien_ml_rt_lib.c FFI helpers, 16 hidden globals).
$(ML_C7A_RT_LIB_LEAVES_O): $(ML_RT_DIR)/kernels/rt_lib_ffi_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

# Freestanding Typed Alien-S Wave 10-Hopper-Flash leaves (WGMMA, Flash FA4/Attn/B128, PagedAttention/DeepSeek MLA).
$(ML_W10_WGMMA_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_w10_wgmma_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto,--allow-fp-simd)
$(ML_W10_FLASH_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_w10_flash_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W10_PAGED_MLA_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_w10_paged_mla_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

# Freestanding Typed Alien-S Wave 8D leaves (NCCL P2P, Llama-3 TP4, EP8 Train, 8-GPU Scale; 48 hidden globals, 0 UND).
$(ML_W8D_NCCL_TP_EP_A_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_w8d_nccl_tp_ep_leaves_a.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,auto)
$(ML_W8D_NCCL_TP_EP_B_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8d_nccl_tp_ep_leaves_b.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,auto)
$(ML_W8D_NCCL_TP_EP_C_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w8d_nccl_tp_ep_leaves_c.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,auto)
# Freestanding Typed Alien-S Wave 11-Hopper-CUDA-Dist-Graph leaves (Optim/ETBE, Dist Graph/One-Shot, FP8/KV-Xfer/CUDA Graph).
$(ML_W11_OPTIM_ETBE_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w11_optim_etbe_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W11_DIST_GRAPH_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_w11_dist_graph_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_W11_FP8_KV_GRAPH_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w11_fp8_kv_graph_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

# Freestanding zero-UND Typed Alien-S W1C CPU plans, validators and ordering for ext/ml/rt_ops.h. The object
# is staged in a private mktemp file and must have no undefined symbols and only hidden global or weak definitions. The
# inspector follows the object's own magic, not the host: readelf for ELF (STV_HIDDEN), nm -m on Darwin or GNU objdump -t
# elsewhere for Mach-O (private external N_PEXT on every defined external symbol, including SECT, ABS, INDR, PBUD, COM); an
# inspector failure, an unknown format or no parsed global fails it. Its plain:<sha256> sidecar and the object are published
# under an exclusive flock on $@.lock (the ML_W2_TAMPERED_OBJS check reads both under a shared lock), so a tampered object is
# rebuilt even with a restored mtime and a concurrent check never sees a sidecar from one build next to the object of
# another. The sidecar also records ML_LEAF_TARGET (plain:<sha256>:<target>:), which that same check compares, so a target
# switch never links the previous target's object.
ML_CPU_LEAF_FLAGS := --alien-s --hidden --allow-fp-simd -O2 --verify-ir
ML_PUBLISH_PAIR_SH = mv -f -- "$$2" "$$3.sha256" && mv -f -- "$$1" "$$3"
$(ML_OPS_PLAN_LEAVES_O): $(ML_RT_DIR)/kernels/rt_ops_plan_leaves.aln build/alien build/alien-ir-verify Makefile
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$(ML_RT_DIR)/kernels" ] || [ -L "$<" ] || [ ! -f "$<" ]; then echo "ERROR: symlinked or missing leaf source refused: $<" >&2; exit 1; fi; \
	if [ -L "$@" ] || [ -d "$@" ] || [ -L "$@.sha256" ] || [ -d "$@.sha256" ]; then echo "ERROR: symlinked or directory leaf object refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD); \
	tmp=$$(mktemp "$(ML_RT_BUILD)/.rt_ops_plan_leaves.XXXXXX"); side=$$(mktemp "$(ML_RT_BUILD)/.rt_ops_plan_leaves.sha.XXXXXX"); trap 'rm -f -- "$$tmp" "$$side"' EXIT; \
	build/alien $(ML_CPU_LEAF_FLAGS) --target "$(ML_LEAF_TARGET)" --out-obj "$$tmp" --file "$<"; \
	if command -v nm >/dev/null 2>&1; then und=$$(nm -u "$$tmp"); if [ -n "$$und" ]; then echo "ERROR: undefined symbols in $@: $$und" >&2; exit 1; fi; else echo "[SKIP] nm not found; skipping UND symbol check for $@"; fi; \
	case "$$(od -An -tx1 -N4 "$$tmp" | tr -d ' \n')" in \
	(7f454c46) syms=$$(readelf -sW "$$tmp"); \
		vis=$$(printf '%s\n' "$$syms" | awk '($$5 == "GLOBAL" || $$5 == "WEAK") && $$7 != "UND" { n++; if ($$6 != "HIDDEN") print $$8 } END { if (!n) print "(none parsed)" }');; \
	(cffaedfe) if [ -n "$(DARWIN_HOST)" ]; then syms=$$(nm -m "$$tmp"); \
			vis=$$(printf '%s\n' "$$syms" | awk '/ external / && !/\(undefined\)/ { n++; if (!/ private external /) print $$NF } END { if (!n) print "(none parsed)" }'); \
		else syms=$$(objdump -t "$$tmp"); \
			vis=$$(printf '%s\n' "$$syms" | awk '$$1 ~ /^[0-9a-fA-F]+$$/ { for (i = 2; i <= NF - 3; i++) if ($$i ~ /^[0-9a-fA-F][0-9a-fA-F]$$/ && $$(i+1) !~ /^[0-9a-fA-F][0-9a-fA-F]$$/ && $$(i+2) ~ /^[0-9a-fA-F][0-9a-fA-F]$$/ && $$(i+3) ~ /^[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]$$/) { ty = $$i; kind = $$(i+1); if (ty ~ /^[01][13579bdfBDF]$$/ && kind != "UND") { n++; if (ty !~ /^1/) print $$NF } break } } END { if (!n) print "(none parsed)" }'); fi;; \
	(*) echo "ERROR: $@ is neither ELF nor Mach-O 64" >&2; exit 1;; \
	esac; \
	if [ -n "$$vis" ]; then echo "ERROR: non-hidden (ELF STV_HIDDEN / Mach-O N_PEXT) global symbols in $@: $$vis" >&2; exit 1; fi; \
	line=$$(if command -v sha256sum >/dev/null 2>&1; then sha256sum -- "$$tmp"; else shasum -a 256 -- "$$tmp"; fi); \
	printf 'plain:%s:%s:\n' "$${line%%[[:space:]]*}" "$(ML_LEAF_TARGET)" > "$$side"; chmod 0644 "$$side"; \
	if command -v flock >/dev/null 2>&1; then \
		if [ -L "$@.lock" ] || ( [ -e "$@.lock" ] && [ ! -f "$@.lock" ] ); then echo "ERROR: symlinked or non-regular leaf lock: $@.lock" >&2; exit 1; fi; \
		flock -x "$@.lock" sh -eu -c '$(ML_PUBLISH_PAIR_SH)' publish "$$tmp" "$$side" "$@"; \
	else \
		sh -eu -c '$(ML_PUBLISH_PAIR_SH)' publish "$$tmp" "$$side" "$@"; \
	fi; \
	trap - EXIT

# Freestanding Typed Alien-S Wave C7B target-scoped leaves:
#   - rt_c7b_interact_leaves.o (2 hidden c7b_interact_* globals -> alien-ml-rt / libalien_ml_rt.so only)
#   - rt_c7b_recsys_e2e_leaves.o (5 CUDA/ABI exports; the control exports that used to sit beside
#     them in rt_recsys_math_leaves.o now live in ext/ml/rt_aln/engines/engine_recsys_e2e*.aln)
$(ML_C7B_INTERACT_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_c7b_interact_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)
$(ML_C7B_RECSYS_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_c7b_recsys_e2e_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto)

# Freestanding Typed Alien-S Wave C8B leaves (Conv1D/TTS/Whisper/Omni/Omni-Talker, 30 hidden globals, --allow-fp-simd).
$(ML_C8B_CONV1D_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_c8b_conv1d_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto,--allow-fp-simd)
$(ML_C8B_TTS_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_c8b_tts_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto,--allow-fp-simd)
$(ML_C8B_AUDIO_OMNI_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_c8b_audio_omni_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto,--allow-fp-simd)

ml-w2-leaves: $(ML_W2_LEAVES_OBJS)
ml-w3-leaves: $(ML_W3_LEAVES_OBJS)
ml-w4-leaves: $(ML_W4_LEAVES_OBJS)
.PHONY: ml-w7b-leaves ml-w7c-leaves ml-w9b-leaves ml-w9a-leaves ml-c7c-leaves ml-w6-plan-leaves ml-w7-cpufused-leaves ml-w7-cuda-ops-leaves ml-w7-rt-leaves ml-w7-tbe-ann-leaves ml-w9c-leaves ml-w8b-cuda-core-leaves ml-w8a-cublas-leaves ml-w8c-dist-leaves ml-dist-llm-leaves ml-w8f-leaves ml-w8e-io-ckpt-leaves ml-w10-hopper-flash-leaves ml-c7b-leaves ml-w8d-nccl-tp-ep-leaves ml-w11-cuda-dist-graph-leaves ml-w10a-plan-p2-leaves ml-w10b-path-cluster-leaves ml-w10c-cuda-attn-opt-leaves ml-w10d-shampoo-cg-leaves ml-c8b-leaves ml-c7a-rt-lib-leaves
ml-w7b-leaves: $(ML_W7B_LEAVES_OBJS)
ml-w7c-leaves: $(ML_W7C_LEAVES_OBJS)
ml-w9b-leaves: $(ML_W9B_LEAVES_OBJS)
ml-w9a-leaves: $(ML_W9A_LEAVES_OBJS)
ml-c7c-leaves: $(ML_C7C_LEAVES_OBJS)
ml-w6-plan-leaves: $(ML_W6_PLAN_LEAVES_OBJS)
ml-w7-cpufused-leaves: $(ML_W7_CPUFUSED_LEAVES_OBJS)
ml-w7-cuda-ops-leaves: $(ML_W7_CUDA_OPS_LEAVES_OBJS)
ml-w7-rt-leaves: $(ML_W7_RT_LEAVES_OBJS)
ml-w7-tbe-ann-leaves: $(ML_W7_TBE_ANN_LEAVES_OBJS)
ml-w9c-leaves: $(ML_W9C_LEAVES_OBJS)
ml-w8b-cuda-core-leaves: $(ML_W8B_CUDA_CORE_LEAVES_OBJS)
ml-w8a-cublas-leaves: $(ML_W8A_CUBLAS_LEAVES_OBJS)
ml-w8c-dist-leaves: $(ML_W8C_DIST_LEAVES_OBJS) $(ML_DIST_LLM_LEAVES_OBJS)
ml-w8f-leaves: $(ML_W8F_SHAMPOO_PRETRAIN_LEAVES_OBJS)
ml-w8e-io-ckpt-leaves: $(ML_W8E_IO_CKPT_LEAVES_OBJS)
ml-w10-hopper-flash-leaves: $(ML_W10_HOPPER_FLASH_LEAVES_OBJS)
ml-c7b-leaves: $(ML_C7B_ALL_LEAVES_OBJS)
ml-w8d-nccl-tp-ep-leaves: $(ML_W8D_NCCL_TP_EP_LEAVES_OBJS) $(ML_W11_CUDA_DIST_GRAPH_LEAVES_OBJS)
ml-w11-cuda-dist-graph-leaves: $(ML_W11_CUDA_DIST_GRAPH_LEAVES_OBJS)
ml-w10a-plan-p2-leaves: $(ML_W10A_PLAN_P2_LEAVES_OBJS)
ml-w10b-path-cluster-leaves: $(ML_W10B_PATH_CLUSTER_LEAVES_OBJS)
ml-w10c-cuda-attn-opt-leaves: $(ML_W10C_CUDA_ATTN_OPT_LEAVES_OBJS)
ml-w10d-shampoo-cg-leaves: $(ML_W10D_SH_CG_LEAVES_OBJS)
ml-c8b-leaves: $(ML_C8B_LEAVES_OBJS)

ml-c7a-rt-lib-leaves: $(ML_C7A_RT_LIB_LEAVES_OBJS)

# Content-verified Wave 4D + 4E + 7A + 7B + 7C + 9B + 9A + C7C + W6-Plan + W7-CPU-Fused + W7-PostPTX-CUDA + W7-RT + W7-TBE-ANN + W9C + W8B + W8A + W8C-Dist + C9E + W9D + W8F + W8E + W10 + W8D + W11 + W10A-Plan-P2 + W10B + W10C-CUDA-Attn-Opt + W10D-Shampoo-CG + C8B + C1-Metal + C7A + RecSys leaf .o integrity (rebuilds tampered .o even with restored mtime or changed MACOS_MINOS).
.PHONY: ml-w4-leaf-force
ml-w4-leaf-force:

ML_W4_LEAF_STALE := $(if $(wildcard $(ML_W4_COMMON_OBJS) $(ML_DIST_LLM_LEAVES_OBJS) $(ML_W8F_SHAMPOO_PRETRAIN_LEAVES_OBJS) $(ML_W8E_IO_CKPT_LEAVES_OBJS) $(ML_W10_HOPPER_FLASH_LEAVES_OBJS) $(ML_C7B_ALL_LEAVES_OBJS) $(ML_W8D_NCCL_TP_EP_LEAVES_OBJS) $(ML_W11_CUDA_DIST_GRAPH_LEAVES_OBJS) $(ML_W10A_PLAN_P2_LEAVES_OBJS) $(ML_W10B_PATH_CLUSTER_LEAVES_OBJS) $(ML_W10C_CUDA_ATTN_OPT_LEAVES_OBJS) $(ML_W10D_SH_CG_LEAVES_OBJS) $(ML_C8B_LEAVES_OBJS) $(ML_C7A_RT_LIB_LEAVES_OBJS) $(ML_C1_METAL_OBJS) $(ML_RT_BUILD)/rt_recsys_e2e_leaves.o),$(strip $(shell \
	for o in $(ML_W4_COMMON_OBJS) $(ML_DIST_LLM_LEAVES_OBJS) $(ML_W8F_SHAMPOO_PRETRAIN_LEAVES_OBJS) $(ML_W8E_IO_CKPT_LEAVES_OBJS) $(ML_W10_HOPPER_FLASH_LEAVES_OBJS) $(ML_C7B_ALL_LEAVES_OBJS) $(ML_W8D_NCCL_TP_EP_LEAVES_OBJS) $(ML_W11_CUDA_DIST_GRAPH_LEAVES_OBJS) $(ML_W10A_PLAN_P2_LEAVES_OBJS) $(ML_W10B_PATH_CLUSTER_LEAVES_OBJS) $(ML_W10C_CUDA_ATTN_OPT_LEAVES_OBJS) $(ML_W10D_SH_CG_LEAVES_OBJS) $(ML_C8B_LEAVES_OBJS) $(ML_C1_METAL_OBJS) $(ML_C7A_RT_LIB_LEAVES_OBJS) $(ML_RT_BUILD)/rt_recsys_e2e_leaves.o; do \
		[ -e "$$o" ] || [ -L "$$o" ] || continue; \
		d="$$(dirname "$$o")"; bad=0; while [ "$$d" != "." ] && [ "$$d" != "/" ]; do [ -L "$$d" ] && { bad=1; break; }; d="$$(dirname "$$d")"; done; \
		if [ "$$bad" -eq 1 ]; then printf '%s ' "$$o"; continue; fi; \
		chk='if [ -L "$$1" ] || [ ! -f "$$1" ] || [ -L "$$1.sha256" ] || [ ! -f "$$1.sha256" ]; then exit 1; fi; want=$$(cut -s -d: -f2 < "$$1.sha256" 2>/dev/null); line=$$(if command -v sha256sum >/dev/null 2>&1; then sha256sum -- "$$1" 2>/dev/null; else shasum -a 256 -- "$$1" 2>/dev/null; fi); got=$${line%%[[:space:]]*}; [ -n "$$want" ] && [ "$$want" = "$$got" ] || exit 1; if [ -n "$$2" ]; then _m=$$(cut -s -d: -f3 < "$$1.sha256" 2>/dev/null); [ "$$_m" = "$$3" ] || exit 1; fi'; \
		if command -v flock >/dev/null 2>&1; then \
			if [ -L "$$o.lock" ] || ( [ -e "$$o.lock" ] && [ ! -f "$$o.lock" ] ); then printf '%s ' "$$o"; continue; fi; \
			flock -s "$$o.lock" sh -c "$$chk" w4st "$$o" "$(DARWIN_HOST)" "$(MACOS_MINOS)" || printf '%s ' "$$o"; \
		else \
			sh -c "$$chk" w4st "$$o" "$(DARWIN_HOST)" "$(MACOS_MINOS)" || printf '%s ' "$$o"; \
		fi; \
	done)))
ifneq ($(ML_W4_LEAF_STALE),)
$(ML_W4D_VLM_LEAVES_O): $(if $(filter $(ML_W4D_VLM_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W4D_QFP8_LEAVES_O): $(if $(filter $(ML_W4D_QFP8_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W4D_FA4_LEAVES_O): $(if $(filter $(ML_W4D_FA4_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W4E_MTL_LEAVES_O): $(if $(filter $(ML_W4E_MTL_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W4E_CUDA_LEAVES_O): $(if $(filter $(ML_W4E_CUDA_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7A_DYN_EMB_LEAVES_O): $(if $(filter $(ML_W7A_DYN_EMB_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7A_PQW_LEAVES_O): $(if $(filter $(ML_W7A_PQW_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7A_PQA_LEAVES_O): $(if $(filter $(ML_W7A_PQA_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7B_HT_LEAVES_O): $(if $(filter $(ML_W7B_HT_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7B_HSTU_LEAVES_O): $(if $(filter $(ML_W7B_HSTU_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_HSTU_CPU_LEAVES_O): $(if $(filter $(ML_HSTU_CPU_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7C_PR1_LEAVES_O): $(if $(filter $(ML_W7C_PR1_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7C_ISTFT_LEAVES_O): $(if $(filter $(ML_W7C_ISTFT_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W9B_CUDA_KV_LEAVES_O): $(if $(filter $(ML_W9B_CUDA_KV_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_CPU_BF16_LEAVES_O): $(if $(filter $(ML_CPU_BF16_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W9A_CPU_BF16_FFI_LEAVES_O): $(if $(filter $(ML_W9A_CPU_BF16_FFI_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_C9E_LEAVES_O): $(if $(filter $(ML_C9E_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_C7C_VK_OPS_LEAVES_O): $(if $(filter $(ML_C7C_VK_OPS_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W6_PLAN_PARSE_LEAVES_O): $(if $(filter $(ML_W6_PLAN_PARSE_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W6_PLAN_GRAPH_LEAVES_O): $(if $(filter $(ML_W6_PLAN_GRAPH_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W6_PLAN_VALID_LEAVES_O): $(if $(filter $(ML_W6_PLAN_VALID_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W6_PLAN_EXEC_LEAVES_O): $(if $(filter $(ML_W6_PLAN_EXEC_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W6_PLAN_MULTI_LEAVES_O): $(if $(filter $(ML_W6_PLAN_MULTI_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7_CF_CORE_LEAVES_O): $(if $(filter $(ML_W7_CF_CORE_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7_CF_WPACK_LEAVES_O): $(if $(filter $(ML_W7_CF_WPACK_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7_CF_LLAMA_LEAVES_O): $(if $(filter $(ML_W7_CF_LLAMA_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7_CF_VERBS_LEAVES_O): $(if $(filter $(ML_W7_CF_VERBS_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7_ETBE_LEAVES_O): $(if $(filter $(ML_W7_ETBE_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7_OPTIM_LEAVES_O): $(if $(filter $(ML_W7_OPTIM_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7_PLANOPS_LEAVES_O): $(if $(filter $(ML_W7_PLANOPS_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7_RT_WIRE_LEAVES_O): $(if $(filter $(ML_W7_RT_WIRE_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7_RT_COMPUTE_LEAVES_O): $(if $(filter $(ML_W7_RT_COMPUTE_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7_RT_BATCH_LEAVES_O): $(if $(filter $(ML_W7_RT_BATCH_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7_RT_RPC_LEAVES_O): $(if $(filter $(ML_W7_RT_RPC_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_TBE_CPU_LEAVES_O): $(if $(filter $(ML_TBE_CPU_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7_TBE_A_LEAVES_O): $(if $(filter $(ML_W7_TBE_A_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7_TBE_B_LEAVES_O): $(if $(filter $(ML_W7_TBE_B_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7_ANN_A_LEAVES_O): $(if $(filter $(ML_W7_ANN_A_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_ANN_OPS_LEAVES_O): $(if $(filter $(ML_ANN_OPS_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W7_ANN_B_LEAVES_O): $(if $(filter $(ML_W7_ANN_B_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W9C_CUDA_RECSYS_FAST_LEAVES_O): $(if $(filter $(ML_W9C_CUDA_RECSYS_FAST_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8B_A_LEAVES_O): $(if $(filter $(ML_W8B_A_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8B_B_LEAVES_O): $(if $(filter $(ML_W8B_B_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8B_C_LEAVES_O): $(if $(filter $(ML_W8B_C_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8A_CUBLAS_A_LEAVES_O): $(if $(filter $(ML_W8A_CUBLAS_A_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8A_CUBLAS_B_LEAVES_O): $(if $(filter $(ML_W8A_CUBLAS_B_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8A_CUBLAS_C_LEAVES_O): $(if $(filter $(ML_W8A_CUBLAS_C_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8C_DIST_A_LEAVES_O): $(if $(filter $(ML_W8C_DIST_A_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8C_DIST_B_LEAVES_O): $(if $(filter $(ML_W8C_DIST_B_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8C_DIST_C_LEAVES_O): $(if $(filter $(ML_W8C_DIST_C_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_DIST_LLM_LEAVES_O): $(if $(filter $(ML_DIST_LLM_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8F_A_LEAVES_O): $(if $(filter $(ML_W8F_A_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8F_B_LEAVES_O): $(if $(filter $(ML_W8F_B_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8F_C_LEAVES_O): $(if $(filter $(ML_W8F_C_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8E_IO_CKPT_A_LEAVES_O): $(if $(filter $(ML_W8E_IO_CKPT_A_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8E_IO_CKPT_B_LEAVES_O): $(if $(filter $(ML_W8E_IO_CKPT_B_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8E_IO_CKPT_C_LEAVES_O): $(if $(filter $(ML_W8E_IO_CKPT_C_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W10_WGMMA_LEAVES_O): $(if $(filter $(ML_W10_WGMMA_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W10_FLASH_LEAVES_O): $(if $(filter $(ML_W10_FLASH_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W10_PAGED_MLA_LEAVES_O): $(if $(filter $(ML_W10_PAGED_MLA_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_C7B_INTERACT_LEAVES_O): $(if $(filter $(ML_C7B_INTERACT_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_C7B_RECSYS_LEAVES_O): $(if $(filter $(ML_C7B_RECSYS_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8D_NCCL_TP_EP_A_LEAVES_O): $(if $(filter $(ML_W8D_NCCL_TP_EP_A_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8D_NCCL_TP_EP_B_LEAVES_O): $(if $(filter $(ML_W8D_NCCL_TP_EP_B_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W8D_NCCL_TP_EP_C_LEAVES_O): $(if $(filter $(ML_W8D_NCCL_TP_EP_C_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W11_OPTIM_ETBE_LEAVES_O): $(if $(filter $(ML_W11_OPTIM_ETBE_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W11_DIST_GRAPH_LEAVES_O): $(if $(filter $(ML_W11_DIST_GRAPH_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W11_FP8_KV_GRAPH_LEAVES_O): $(if $(filter $(ML_W11_FP8_KV_GRAPH_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W10A_PLAN_P2_A_LEAVES_O): $(if $(filter $(ML_W10A_PLAN_P2_A_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W10A_PLAN_P2_B_LEAVES_O): $(if $(filter $(ML_W10A_PLAN_P2_B_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W10A_PLAN_P2_C_LEAVES_O): $(if $(filter $(ML_W10A_PLAN_P2_C_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W10B_A_LEAVES_O): $(if $(filter $(ML_W10B_A_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W10B_B_LEAVES_O): $(if $(filter $(ML_W10B_B_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W10B_C_LEAVES_O): $(if $(filter $(ML_W10B_C_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W10C_A_LEAVES_O): $(if $(filter $(ML_W10C_A_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W10C_B_LEAVES_O): $(if $(filter $(ML_W10C_B_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W10C_C_LEAVES_O): $(if $(filter $(ML_W10C_C_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W10D_SH_CG_A_LEAVES_O): $(if $(filter $(ML_W10D_SH_CG_A_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_W10D_SH_CG_B_LEAVES_O): $(if $(filter $(ML_W10D_SH_CG_B_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_C8B_CONV1D_LEAVES_O): $(if $(filter $(ML_C8B_CONV1D_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_C8B_TTS_LEAVES_O): $(if $(filter $(ML_C8B_TTS_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_C8B_AUDIO_OMNI_LEAVES_O): $(if $(filter $(ML_C8B_AUDIO_OMNI_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_C1_VK_MTL_LEAVES_O): $(if $(filter $(ML_C1_VK_MTL_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_C7A_RT_LIB_LEAVES_O): $(if $(filter $(ML_C7A_RT_LIB_LEAVES_O),$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
$(ML_RT_BUILD)/rt_recsys_e2e_leaves.o: $(if $(filter $(ML_RT_BUILD)/rt_recsys_e2e_leaves.o,$(ML_W4_LEAF_STALE)),ml-w4-leaf-force)
endif

# Freestanding Typed Alien-S Wave 4D + Wave 4E leaves (VLM/ViT/RL, Quant/FP8, FA4/SHM/RQ, Metal/FFI, CUDA ops).
$(ML_W4D_VLM_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w4d_vlm_vit_rl_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w4d-vlm-vit-rl-leaves-src,--allow-fp-simd)
$(ML_W4D_QFP8_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w4d_quant_fp8_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w4d-quant-fp8-leaves-src,--allow-fp-simd)
$(ML_W4D_FA4_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w4d_fa4_shm_rq_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w4d-fa4-shm-rq-leaves-src)
$(ML_W4E_MTL_LEAVES_O): $(ML_RT_DIR)/kernels/rt_wave_mods/rt_w4e_metal_ffi_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w4e-metal-ffi-leaves-src)
$(ML_W4E_CUDA_LEAVES_O): $(ML_RT_DIR)/kernels/rt_tail_mods/rt_w4e_cuda_ops_leaves.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,xa-w4e-cuda-ops-leaves-src)
# Freestanding Typed Alien-S Wave 7A leaves (rt_dyn_emb.h + rt_parquet_ops.h).
$(ML_W7A_DYN_EMB_LEAVES_O): $(ML_RT_DIR)/kernels/rt_core_mods/rt_dyn_emb_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,xa-de-layout-src xa-de-fp-src xa-de-ht-src xa-de-evict-src xa-de-ops-a-src xa-de-ops-b-src)
$(ML_W7A_PQW_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_parquet_wire_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,xa-pqw-layout-src xa-pqw-codec-src xa-pqw-rle-src xa-pqw-thrift-a-src xa-pqw-thrift-b-src xa-pqw-schema-src xa-pqw-schema-b-src xa-pqw-footer-src xa-pqw-chunk-src xa-pqw-page-src)
$(ML_W7A_PQA_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_parquet_arrow_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,xa-pqa-layout-src xa-pqa-fb-a-src xa-pqa-fb-b-src xa-pqa-fb-c-src xa-pqa-views-a-src xa-pqa-views-b-src xa-pqa-hash-src xa-pqa-proj-a-src xa-pqa-proj-b-src)
# Freestanding Typed Alien-S Wave 7B leaves (rt_hybrid_tbe.h + rt_hstu_ops.h).
$(ML_W7B_HT_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_hybrid_tbe_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,auto)
$(ML_W7B_HSTU_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_hstu_ops_leaves.aln $(ML_W3_LEAF_DEPS)
	$(call ML_BUILD_W3_LEAF_CMD,auto)
$(ML_HSTU_CPU_LEAVES_O): $(ML_RT_DIR)/kernels/rt_cuda_mods/rt_hstu_ops.aln $(ML_FS_LEAF_DEPS)
	$(call ML_BUILD_FS_LEAF_CMD,auto,--allow-fp-simd)

# The Pure Alien runtime serves CPU on Linux by default, and 0 keeps the legacy C rules below as
# the named rollback route. Pure GPU dispatch hasn't got live core or attention drivers yet, so
# the default daemon also gets the legacy GPU companion that lib/ml/runtime_build.aln publishes
# beside it, and the daemon execs that companion for CUDA, auto, Metal and Vulkan. Calling that
# a pure GPU cutover would be a lie, and the split goes away with the companion. The default
# can't be a bare 1 yet, because the builder makes native ELF for Linux only and CI still builds
# ml-runtime on macOS. Darwin therefore defaults to 0, while an explicit 1 there refuses rather
# than quietly keeping C. Only the selected branch defines the artifact rules.
ML_RT_CUTOVER ?= $(if $(filter Linux,$(HOST_OS)),1,0)
# The phony prerequisite makes make ask the builder every time, because the builder stamp
# (<out>.pure.sha256, covering staged sources, tools, target and link settings) decides what
# is current. A file target keyed on the tools and builder alone would miss a bridge edit, and
# naming the stamp as a prerequisite would not help either, since only the builder can tell
# that its inputs moved. On a cache hit the builder rewrites nothing, so make re-stats the
# artifact, sees the same mtime, and leaves downstream consumers alone. The canonical command
# is the only exemption from the legacy-alias refusal; --out and ML_PURE_PATH_SH still refuse
# these paths, so the side targets cannot clobber the defaults by an override. The refusal
# branches carry the same prerequisite, so artifacts that are already there cannot make a bad
# value, a non-Linux host or a relocated build directory look up to date.
.PHONY: ml-rt-cutover-force
ml-rt-cutover-force:
ifeq ($(ML_RT_CUTOVER),1)
ifeq ($(HOST_OS),Linux)
ifeq ($(ML_RT_BUILD),ext/ml/build)
# The companion's builder owns its cache just as the pure builder owns a stamp, so make asks it
# every time and a hit rewrites nothing. It comes first, because a daemon published before its
# GPU half could be launched in between and would refuse CUDA instead of serving it.
$(ML_RT_BUILD)/alien-ml-rt-legacy-gpu: $(ML_PURE_TOOLS) tools/scripts/ml_build/build-ml-legacy-gpu.aln ml-rt-cutover-force
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/ml_build/build-ml-legacy-gpu.aln --repo . --daemon $(ML_RT_BUILD)/alien-ml-rt
$(ML_RT_BUILD)/alien-ml-rt: $(ML_PURE_TOOLS) $(ML_PURE_BUILDER) $(ML_RT_BUILD)/alien-ml-rt-legacy-gpu ml-rt-cutover-force
	@set -eu; $(SCRIPT_CACHE_SH); $(ML_PURE_RUN) --canonical . daemon
$(ML_RT_BUILD)/libalien_ml_rt.so: $(ML_PURE_TOOLS) $(ML_PURE_BUILDER) ml-rt-cutover-force
	@set -eu; $(SCRIPT_CACHE_SH); $(ML_PURE_RUN) --canonical . shared
else
# The canonical builder owns the fixed default paths, so a relocated build directory would name
# targets the recipe never publishes. Refuse that combination instead of building somewhere else.
$(ML_RT_BUILD)/alien-ml-rt $(ML_RT_BUILD)/libalien_ml_rt.so: ml-rt-cutover-force
	@echo "ERROR: ML_RT_CUTOVER=1 publishes the fixed ext/ml/build defaults and does not accept a relocated ML_RT_BUILD" >&2; exit 1
endif
else
$(ML_RT_BUILD)/alien-ml-rt $(ML_RT_BUILD)/libalien_ml_rt.so: ml-rt-cutover-force
	@echo "ERROR: ML_RT_CUTOVER=1 needs a Linux host, because the builder does not make a Pure Alien build for this host yet" >&2; exit 1
endif
else ifeq ($(ML_RT_CUTOVER),0)
$(ML_RT_BUILD)/alien-ml-rt: $(ML_RT_DIR)/alien_ml_rt.c $(ML_VULKAN_SRCS) $(ML_VK_DISP_LEAVES_O) $(ML_VK_DISP_MAP) $(ML_HOPPER_SOC_SRCS) $(ML_HSOC_LEAVES_O) $(ML_HSOC_PTX_DEP) $(ML_GEN_PTX_DEP) $(ML_GEN_SPIRV_DEP) $(ML_GEN_MSL_DEP) $(ML_W2_LEAVES_OBJS) $(ML_W3_LEAVES_OBJS) $(ML_W4_COMMON_OBJS) $(ML_DIST_LLM_LEAVES_OBJS) $(ML_W8F_SHAMPOO_PRETRAIN_LEAVES_OBJS) $(ML_W8E_IO_CKPT_LEAVES_OBJS) $(ML_W10_HOPPER_FLASH_LEAVES_OBJS) $(ML_C7B_LEAVES_OBJS) $(ML_W8D_NCCL_TP_EP_LEAVES_OBJS) $(ML_W11_CUDA_DIST_GRAPH_LEAVES_OBJS) $(ML_W10A_PLAN_P2_LEAVES_OBJS) $(ML_W10B_PATH_CLUSTER_LEAVES_OBJS) $(ML_W10C_CUDA_ATTN_OPT_LEAVES_OBJS) $(ML_W10D_SH_CG_LEAVES_OBJS) $(ML_C8B_LEAVES_OBJS) $(ML_C1_METAL_OBJS) $(ML_C7A_RT_LIB_LEAVES_OBJS) $(ML_RT_HEADERS) $(ML_RT_METAL) $(ML_RT_PACK_DEP) $(ML_RT_PACK_MODE) Makefile
	mkdir -p $(ML_RT_BUILD)
	@set -eu; $(ML_CHECK_CONSUMED_SRCS_SH)
	$(CC) $(ML_RT_FLAGS) -I$(ML_RT_BUILD) $(ML_RT_PACK_INC) $(ML_RT_SRC_DIR)/alien_ml_rt.c $(ML_RT_VULKAN_BUILD_SRCS) $(ML_VK_DISP_FLAGS) $(ML_RT_HOPPER_SOC_BUILD_SRCS) $(ML_RT_METAL) $(ML_GEN_SPIRV_OBJ) $(ML_RT_PACK_OBJ) $(ML_HSOC_LEAVES_O) $(ML_W2_RT_OBJS) $(ML_W3_LEAVES_OBJS) $(ML_W4_COMMON_OBJS) $(ML_DIST_LLM_LEAVES_OBJS) $(ML_W8F_SHAMPOO_PRETRAIN_RT_OBJS) $(ML_W8E_IO_CKPT_LEAVES_OBJS) $(ML_W10_HOPPER_FLASH_LEAVES_OBJS) $(ML_C7B_LEAVES_OBJS) $(ML_W8D_NCCL_TP_EP_LEAVES_OBJS) $(ML_W11_CUDA_DIST_GRAPH_LEAVES_OBJS) $(ML_W10A_PLAN_P2_LEAVES_OBJS) $(ML_W10B_PATH_CLUSTER_LEAVES_OBJS) $(ML_W10C_CUDA_ATTN_OPT_LEAVES_OBJS) $(ML_W10D_SH_CG_LEAVES_OBJS) $(ML_C8B_LEAVES_OBJS) $(ML_C1_METAL_OBJS) -o $@ $(ML_RT_LIBS)

$(ML_RT_BUILD)/libalien_ml_rt.so: $(ML_RT_DIR)/alien_ml_rt_lib.c $(ML_RT_DIR)/alien_ml_dlpack.c $(ML_RT_DIR)/alien_ml_rt.c $(ML_RT_DIR)/rt_dw_stream.c $(ML_DLPACK_LEAVES_O) $(ML_DW_LEAVES_O) $(ML_VULKAN_SRCS) $(ML_VK_DISP_LEAVES_O) $(ML_VK_DISP_MAP) $(ML_HOPPER_SOC_SRCS) $(ML_HSOC_LEAVES_O) $(ML_HSOC_PTX_DEP) $(ML_GEN_PTX_DEP) $(ML_GEN_SPIRV_DEP) $(ML_GEN_MSL_DEP) $(ML_W2_LEAVES_OBJS) $(ML_W3_LEAVES_OBJS) $(ML_W4_COMMON_OBJS) $(ML_DIST_LLM_LEAVES_OBJS) $(ML_W8F_SHAMPOO_PRETRAIN_LEAVES_OBJS) $(ML_W8E_IO_CKPT_LEAVES_OBJS) $(ML_W10_HOPPER_FLASH_LEAVES_OBJS) $(ML_C7B_LEAVES_OBJS) $(ML_W8D_NCCL_TP_EP_LEAVES_OBJS) $(ML_W11_CUDA_DIST_GRAPH_LEAVES_OBJS) $(ML_W10A_PLAN_P2_LEAVES_OBJS) $(ML_W10B_PATH_CLUSTER_LEAVES_OBJS) $(ML_W10C_CUDA_ATTN_OPT_LEAVES_OBJS) $(ML_W10D_SH_CG_LEAVES_OBJS) $(ML_C8B_LEAVES_OBJS) $(ML_C1_METAL_OBJS) $(ML_C7A_RT_LIB_LEAVES_OBJS) $(ML_RT_HEADERS) $(ML_RT_METAL) $(ML_RT_PACK_DEP) $(ML_RT_PACK_MODE) Makefile
	mkdir -p $(ML_RT_BUILD)
	@set -eu; $(ML_CHECK_CONSUMED_SRCS_SH); \
	for _o in $(ML_DLPACK_LEAVES_O) $(ML_DW_LEAVES_O); do if [ -L "$$_o" ] || [ ! -f "$$_o" ]; then echo "ERROR: consumed leaf object symlinked or missing: $$_o" >&2; exit 1; fi; done; \
	if [ -L "$@" ] || [ -d "$@" ]; then echo "ERROR: symlinked or directory target refused: $@" >&2; exit 1; fi; \
	tmp_dir=$$(mktemp -d "$(ML_RT_BUILD)/.ml-rt-lib.XXXXXX"); trap 'rm -rf -- "$$tmp_dir"' EXIT; \
	so_tmp="$$tmp_dir/libalien_ml_rt.so"; \
	leaf_objs="$(strip $(ML_DLPACK_LEAVES_O) $(ML_DW_LEAVES_O) $(ML_HSOC_LEAVES_O) $(ML_GEN_SPIRV_OBJ) $(ML_RT_PACK_OBJ) $(ML_W2_LEAVES_OBJS) $(ML_W3_LEAVES_OBJS) $(ML_W4_COMMON_OBJS) $(ML_DIST_LLM_LEAVES_OBJS) $(ML_W8F_SHAMPOO_PRETRAIN_LEAVES_OBJS) $(ML_W8E_IO_CKPT_LEAVES_OBJS) $(ML_W10_HOPPER_FLASH_LEAVES_OBJS) $(ML_C7B_LEAVES_OBJS) $(ML_W8D_NCCL_TP_EP_LEAVES_OBJS) $(ML_W11_CUDA_DIST_GRAPH_LEAVES_OBJS) $(ML_W10A_PLAN_P2_LEAVES_OBJS) $(ML_W10B_PATH_CLUSTER_LEAVES_OBJS) $(ML_W10C_CUDA_ATTN_OPT_LEAVES_OBJS) $(ML_W10D_SH_CG_LEAVES_OBJS) $(ML_C8B_LEAVES_OBJS) $(ML_C1_METAL_OBJS) $(ML_C7A_RT_LIB_LEAVES_OBJS))"; \
	if [ -n "$$leaf_objs" ]; then \
		if [ "$(DARWIN_HOST)" != "" ]; then \
			$(CC) $(ML_RT_FLAGS) -I$(ML_RT_BUILD) $(ML_RT_PACK_INC) -fPIC $(ML_RT_SHARED) -fvisibility=hidden $(ML_RT_SRC_DIR)/alien_ml_rt_lib.c $(ML_RT_VULKAN_BUILD_SRCS) $(ML_VK_DISP_FLAGS) $(ML_RT_HOPPER_SOC_BUILD_SRCS) $(ML_RT_METAL) $$leaf_objs -Wl,-unexported_symbol,_dlp_as_* -Wl,-unexported_symbol,_dw_fs_* -Wl,-unexported_symbol,_hsoc_fs_* -Wl,-unexported_symbol,_ptxz_* -Wl,-unexported_symbol,_spv_as_* -Wl,-unexported_symbol,_gemm_* -Wl,-unexported_symbol,_gm_* -Wl,-unexported_symbol,_neon_* -Wl,-unexported_symbol,_nn_* -Wl,-unexported_symbol,_qd_* -Wl,-unexported_symbol,_qdl_* -Wl,-unexported_symbol,_pg_* -Wl,-unexported_symbol,_dw_* -Wl,-unexported_symbol,_fp8_* -Wl,-unexported_symbol,_ckpt_* -Wl,-unexported_symbol,_rse_* -Wl,-unexported_symbol,_ck_* -Wl,-unexported_symbol,_xf_* -Wl,-unexported_symbol,_w2gf_* -Wl,-unexported_symbol,_w2gm_* -Wl,-unexported_symbol,_w2gp_* -Wl,-unexported_symbol,_w2ga_* -Wl,-unexported_symbol,_vd_as_* -Wl,-unexported_symbol,_jag_as_* -Wl,-unexported_symbol,_dn_as_* -Wl,-unexported_symbol,_nv_as_* -Wl,-unexported_symbol,_tts_as_* -Wl,-unexported_symbol,_flx_as_* -Wl,-unexported_symbol,_vit_as_* -Wl,-unexported_symbol,_qs_as_* -Wl,-unexported_symbol,_cmn_as_* -Wl,-unexported_symbol,_dist_as_* -Wl,-unexported_symbol,_dma_as_* -Wl,-unexported_symbol,_dg_as_* -Wl,-unexported_symbol,_w5a_cp_* -Wl,-unexported_symbol,_w5a_ld_* -Wl,-unexported_symbol,_w5a_md_* $(ML_W3_DARWIN_HIDE) -Wl,-unexported_symbol,_w4a_* -Wl,-unexported_symbol,_w4b_* -Wl,-unexported_symbol,_w4c_* -Wl,-unexported_symbol,_w4d_* -Wl,-unexported_symbol,_w4e_* -Wl,-unexported_symbol,_de_as_* -Wl,-unexported_symbol,_pq_as_* -Wl,-unexported_symbol,_pqa_as_* -Wl,-unexported_symbol,_ht_as_* -Wl,-unexported_symbol,_hstu_as_* -Wl,-unexported_symbol,_pr1_as_* -Wl,-unexported_symbol,_kv_as_* -Wl,-unexported_symbol,_bf16ffi_as_* -Wl,-unexported_symbol,_vkops_* -Wl,-unexported_symbol,_w6p_* -Wl,-unexported_symbol,_w6g_* -Wl,-unexported_symbol,_w6v_* -Wl,-unexported_symbol,_w6e_* -Wl,-unexported_symbol,_w7cf_* -Wl,-unexported_symbol,_w7_* -Wl,-unexported_symbol,_w7rt_* -Wl,-unexported_symbol,_w7_tbe_* -Wl,-unexported_symbol,_w7_ann_* -Wl,-unexported_symbol,_rcf_as_* -Wl,-unexported_symbol,_w8b_* -Wl,-unexported_symbol,_w8a_* -Wl,-unexported_symbol,_w8c_* -Wl,-unexported_symbol,_c9e_* -Wl,-unexported_symbol,_dllm_as_* -Wl,-unexported_symbol,_w8f_* -Wl,-unexported_symbol,_w8e_* -Wl,-unexported_symbol,_w7dl_* -Wl,-unexported_symbol,_w7fp_* -Wl,-unexported_symbol,_w7in_* -Wl,-unexported_symbol,_c7b_* -Wl,-unexported_symbol,_w8d_* -Wl,-unexported_symbol,_w10_* -Wl,-unexported_symbol,_w11_* $(ML_CPU_DARWIN_HIDE) -Wl,-unexported_symbol,_w10a_* -Wl,-unexported_symbol,_w10b_* -Wl,-unexported_symbol,_w10c_* -Wl,-unexported_symbol,_w10d_* -Wl,-unexported_symbol,_vml_as_* -Wl,-unexported_symbol,_mtl_as_* -Wl,-unexported_symbol,_c7a_ffi_* -Wl,-unexported_symbol,_c8b_* -Wl,-unexported_symbol,_vkdisp_* -Wl,-unexported_symbol,_rt_vulkan_run_job -o "$$so_tmp" $(ML_RT_LIBS); \
		else \
			leaf_a="$$tmp_dir/libml_fs_leaves.a"; \
			ar rcs "$$leaf_a" $$leaf_objs; \
			$(CC) $(ML_RT_FLAGS) -I$(ML_RT_BUILD) $(ML_RT_PACK_INC) -fPIC $(ML_RT_SHARED) -fvisibility=hidden $(ML_RT_SRC_DIR)/alien_ml_rt_lib.c $(ML_RT_VULKAN_BUILD_SRCS) $(ML_VK_DISP_FLAGS) $(ML_RT_HOPPER_SOC_BUILD_SRCS) $(ML_RT_METAL) "$$leaf_a" -Wl,--exclude-libs,libml_fs_leaves.a -o "$$so_tmp" $(ML_RT_LIBS); \
		fi; \
	else \
		$(CC) $(ML_RT_FLAGS) -I$(ML_RT_BUILD) $(ML_RT_PACK_INC) -fPIC $(ML_RT_SHARED) -fvisibility=hidden $(ML_RT_SRC_DIR)/alien_ml_rt_lib.c $(ML_RT_VULKAN_BUILD_SRCS) $(ML_VK_DISP_FLAGS) $(ML_RT_HOPPER_SOC_BUILD_SRCS) $(ML_RT_METAL) -o "$$so_tmp" $(ML_RT_LIBS); \
	fi; \
	mv -f -- "$$so_tmp" "$@"; rm -rf -- "$$tmp_dir"; trap - EXIT
else
$(ML_RT_BUILD)/alien-ml-rt $(ML_RT_BUILD)/libalien_ml_rt.so: ml-rt-cutover-force
	@echo "ERROR: ML_RT_CUTOVER must be 0 or 1" >&2; exit 1
endif

# Run only the lib suites (also part of `make test` via alien-runner): json/path/jsonl/sse/jsonrpc, fs_safe,
# str/sjson/cli (+ raising paths) and sh/bench/testkit across -O1/-O2/GC64K/air-m4b, plus Lean extraction of path
PKG_TEST_JOBS ?= 16
PKG_TEST_SECTIONS ?= all
PKG_TEST_HAL ?= 1
test-lib: build/alien-compiler build/alien build/alien-run build/alien-eval build/alien-air-eval build/alien-surface
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/run_pkg_test.aln --jobs $(PKG_TEST_JOBS) $(PKG_TEST_ARGS) $(PKG_TEST_SECTIONS)
	@if [ "$(PKG_TEST_HAL)" = "1" ]; then set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir tests/os tests/os/hal/run_alienhal_platform_test.aln; fi

# Fast library tier (-O2 + -O2 GC64K across PKG_TEST_JOBS workers; omits -O1 duplicates & QEMU aarch64).
test-lib-fast: build/alien-compiler build/alien build/alien-run build/alien-eval build/alien-air-eval build/alien-surface
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/run_pkg_test.aln --fast --jobs $(PKG_TEST_JOBS) $(PKG_TEST_ARGS) all
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir tests/os tests/os/hal/run_alienhal_platform_test.aln

# Run AlienWeb regressions. Use WEB_TEST_ARGS='--full -j 4' to include the long fuzz and DST suites.
test-web: build/alien-compiler build/alien build/alien-run build/alien-fmt build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/web/run_web_tests.aln $(WEB_TEST_ARGS)

# Run pure AlienMVC runtime, macro, wasm32 and incremental-compilation regressions.
MVC_TEST_JOBS ?= 16
test-mvc: build/alien-compiler build/alien build/alien-run build/alien-link build/alien-mvc build/alien-ir-verify build/alien-air-eval
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/mvc/run_mvc_tests.aln --jobs $(MVC_TEST_JOBS) $(MVC_TEST_ARGS)

# Fast AlienMVC tier (-O2 suites + negative/wasm/integration in parallel; omits -O1 duplicates & QEMU aarch64).
test-mvc-fast: build/alien-compiler build/alien build/alien-run build/alien-link build/alien-mvc
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/mvc/run_mvc_tests.aln --fast --jobs $(MVC_TEST_JOBS) $(MVC_TEST_ARGS)

# Run Alien Surface Syntax (.alh <-> .aln) tests (One-Reader oracle, grammar, corpus round-trip, E2E CLI & ALMAP1).
test-surface: build/alien-compiler build/alien build/alien-run build/alien-tv build/alien-surface
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/surface/run_surface_tests.aln

# Run all AlienDB test suites in parallel (override DB_TEST_JOBS=N).
DB_TEST_JOBS ?= 16
test-db: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir tools/scripts tests/db/run_all_db_tests.aln --jobs $(DB_TEST_JOBS)

# Run the AlienDB Mobile pure-engine suites in tests/db_mobile/ (docs/designs/db/alien-db-mobile-design.md). DB_MOBILE_TEST_JOBS must
# be one integer in 1..16, so the setting can never carry other runner options (such as --filter) into make check.
DB_MOBILE_TEST_JOBS ?= 8
DB_MOBILE_JOB_VALUES := 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16
DB_MOBILE_JOBS_GUARD = $(if $(filter-out 1,$(words $(DB_MOBILE_TEST_JOBS)))$(filter-out $(DB_MOBILE_JOB_VALUES),$(DB_MOBILE_TEST_JOBS)),$(error DB_MOBILE_TEST_JOBS must be one integer in 1..16))
# Fail fast: a bad value stops make check before any prerequisite runs.
ifneq ($(filter check test-db-mobile,$(MAKECMDGOALS)),)
$(DB_MOBILE_JOBS_GUARD)
endif
test-db-mobile: build/alien-compiler build/alien build/alien-run build/alien-fmt build/alien-ir-verify
	$(DB_MOBILE_JOBS_GUARD)
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir tools/scripts tests/db_mobile/run_db_mobile_tests.aln --jobs $(strip $(DB_MOBILE_TEST_JOBS))

# Run the audio_rt suites and Lean gate in tests/audio_rt/ (docs/designs/audio/alien-audio-dsp-design.md). Without lean the
# Lean proofs are skipped with a [SKIP] line; make verify-audio-rt fails closed instead.
AUDIO_RT_TEST_JOBS ?= 4
test-audio-rt: build/alien-compiler build/alien build/alien-run build/alien-lean build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir tools/scripts tests/audio_rt/run_audio_rt_tests.aln --jobs $(AUDIO_RT_TEST_JOBS)

# Verify the audio_rt Lean 4 gate (docs/designs/audio/alien-audio-dsp-design.md section 6.4): the generated
# bench/verify/audio_rt/AdspCertificates.lean must equal the audio_rt.cert rendering of
# bench/verify/audio_rt/AdspModel.lean.in byte for byte, bench/verify/audio_rt/AdspHelpers.lean must match
# the fresh alien-lean extraction of lib/audio_rt/voice_alloc.aln, and AdspCertificates.lean, AdspHelpers.lean
# and NativePlanProofs.lean must all pass run_verify.aln --verify-acr-file (0 sorry, every theorem
# axiom-audited, exact Lean 4.36.0) with negative tests. FAILS, exit 1, if lean is missing.
verify-audio-rt: build/alien-compiler build/alien build/alien-run build/alien-lean
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	test -f bench/verify/audio_rt/AdspCertificates.lean; \
	test -f bench/verify/audio_rt/AdspHelpers.lean; \
	MUTANT_JOBS="$(MUTANT_JOBS)" build/alien-run --lib-dir lib --lib-dir tools/scripts tests/audio_rt/run_audio_rt_tests.aln --lean-only --require-lean

# Run AlienDW warehouse regression suite and open-format interop test (a [SKIP] when its engines are absent).
# The seven dw_* suites run in parallel, each in its own process and temp directory. DW_TEST_JOBS must be one
# integer in 1..64 (1 runs them serially), so the setting can never carry other runner options (such as --fast or --shard). Each
# suite gets 2,400 seconds instead of the runner's 1,500, since four suites that share four hosted vCPUs each take longer.
DW_TEST_JOBS ?= 4
DW_JOBS := $(strip $(value DW_TEST_JOBS))
DW_JOB_VALUES := 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 41 42 43 44 45 46 47 48 49 50 51 52 53 54 55 56 57 58 59 60 61 62 63 64
DW_JOBS_GUARD = $(if $(filter-out 1,$(words $(DW_JOBS)))$(filter-out $(DW_JOB_VALUES),$(DW_JOBS)),$(error DW_TEST_JOBS must be one integer in 1..64))
# Fail fast: a bad value stops make test-dw before any prerequisite runs.
DW_JOBS_CHECK := $(if $(filter test-dw,$(MAKECMDGOALS)),$(DW_JOBS_GUARD))
test-dw: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	$(DW_JOBS_GUARD)
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" PKG_TEST_SECTION_TIMEOUT=2400 PKG_TEST_LIST_CHECKS=1 ./tests/run_pkg_test.aln --jobs "$(DW_JOBS)" dw
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib bench/dw/test_w7d_open_interop.aln

# Run AlienTouch consolidated mobile/Wasm/AOT test suite (including opt-in AlienTouch Kit).
test-touch: build/alien-compiler build/alien build/alien-ir-verify build/alien-run build/alien-verify build/alien-fmt build/alien-lean
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; TD=$$(mktemp -d); trap 'rm -rf "$$TD"' EXIT; trap 'exit 1' HUP INT TERM; build/alien-run --lib-dir lib tests/touch/run_touch_tests.aln "$$TD"
	@$(MAKE) test-touch-kit

# Run AlienTouch Kit (touch_kit) opt-in UI & App Services test, parity, and zero-bloat suite.
test-touch-kit: tools
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/touch_kit/run_touch_kit_tests.aln

# Run AlienTouch native Swift 6 + Kotlin/Compose codegen 4-engine parity and eject gate.
test-touch-native-codegen: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; TD=$$(mktemp -d); trap 'rm -rf "$$TD"' EXIT; trap 'exit 1' HUP INT TERM; build/alien-run --lib-dir lib --lib-dir tests/touch tests/touch/aot/test_native_codegen_parity.aln "$$TD"

# Run the mobile media suite: golden vectors, PNG and VP8L presubmit fuzz tiers, extraction freshness, and the wasm32 build check
# (fast tier by default; MEDIA_TIER=full runs the 100,000-mutant tier and adds -O1, -O1 GC64K, and AArch64 under qemu-aarch64).
test-media: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; TD=$$(mktemp -d); trap 'rm -rf "$$TD"' EXIT; trap 'exit 1' HUP INT TERM; WFLAG="--require-wasm-rt"; [ "$${MEDIA_WASM_OPT:-0}" = "1" ] && WFLAG=""; build/alien-run --lib-dir lib --lib-dir tools/scripts tests/media/run_media_tests.aln $$WFLAG "$$TD"

# Run the mobile media benchmark: pinned C arms, parity, and timed rounds (MEDIA_BENCH_DIR, MEDIA_BENCH_ROUNDS,
# MEDIA_BENCH_CPU; see bench/media/README.md for the oracle job and chart regeneration).
bench-media: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; TD=$${MEDIA_BENCH_DIR:-$$(mktemp -d)}; build/alien-run --lib-dir lib --lib-dir tools/scripts --lib-dir tests/media bench/media/run.aln "$$TD" $${MEDIA_BENCH_ROUNDS:-3} $${MEDIA_BENCH_CPU:-4}

# Run AlienBrowser security, corpus, fuzz, and regression test suite.
test-browser: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln

# Run only the suite of the AlienBrowser V18 Mac benchmark runner, which is also part of test-browser. It needs no Mac.
test-browser-macos: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir bench/browser/macos --lib-dir tests/browser tests/browser/run_macos_v18_test.aln

# Run AlienGames SDK v0.1, Saucer Breaker, schema-hash drift, static site build, and Wasm32 E2E tests.
test-game: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/game/run_game_tests.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/game/test_android_game.aln

# Idempotently rebuild, E2E-gate (18 groups), and deploy ONLY gh-pages playground/ (skips when BUILD_SHA.txt matches;
# pass DEPLOY_PLAYGROUND_ARGS=--force or --dry-run). check-oss-playground-drift exits 1 when the deployed playground is stale.
DEPLOY_PLAYGROUND_ARGS ?=
deploy-oss-playground: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/deploy_oss_playground.aln $(DEPLOY_PLAYGROUND_ARGS)

check-oss-playground-drift: build/alien-compiler build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/deploy_oss_playground.aln --check

# Build the zero-server AlienGames Wasm32 showcase static site into build/games-site/.
games-site: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/build-games-site.aln

# Run Alien-ML CPU fast regression suites in parallel (m0,m1a,m1b,m2b,m3a,m3b,m4,serve,train,pure_gpu; pass ML_TEST_ARGS=--full for m2a+m8;
# ML_TEST_SUITE=cpu_a .. cpu_f runs one of six parts of the workers (the default cpu runs them all in the one existing job; use ML_TEST_JOBS=2 for a part on 4 vCPUs,
# since each suite already compiles up to five files at once; several leaf suites need the ml-runtime outputs; pass ML_TEST_TAIL=0 on non-final CI shards to run the trailing checks once),
# then the m15 model auto-detector + alien-ml-rt size ratchet suite and the ratchet itself (`--check`).
ML_TEST_JOBS ?= 8
ML_TEST_SUITE ?= cpu
ML_TEST_TAIL ?= 1
PURE_ALN_GPU_RUN_SH = _pg_flags="$(PURE_ALN_GPU_FLAGS)"; if [ -n "$(PURE_ALN_GPU_BASE_REF)" ]; then build/alien-run --lib-dir lib tools/scripts/check-pure-aln-gpu.aln --check --base-ref "$(PURE_ALN_GPU_BASE_REF)" $$_pg_flags; elif git cat-file -e origin/main:tools/scripts/ptx_retirement_manifest.sexp 2>/dev/null; then build/alien-run --lib-dir lib tools/scripts/check-pure-aln-gpu.aln --check $$_pg_flags; else echo "[SKIP] base freeze: origin/main lacks tools/scripts/ptx_retirement_manifest.sexp (using --allow-missing-base-manifest)"; build/alien-run --lib-dir lib tools/scripts/check-pure-aln-gpu.aln --check --allow-missing-base-manifest $$_pg_flags; fi

.PHONY: test-ml-w6
test-ml-w6: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --strict-types --lib-dir lib --lib-dir bench/ml/w6 --lib-dir tests/ml/w6 tests/ml/w6/w6_vl_cases_test.aln

# An ML_TEST_TAIL that the caller sets goes to the runner too, which fails unless 1 stands with its last cpu part and 0 with the
# others. Without one, a part still runs by hand, with the trailing checks after it.
test-ml-cpu: build/alien-compiler build/alien build/alien-run build/alien-ir-verify $(if $(filter 1,$(words $(ML_TEST_TAIL))),$(if $(filter 1,$(ML_TEST_TAIL)),test-ml-w6)) $(if $(filter 1,$(ML_CAN_BUILD_ML_RT_LIB)),ml-runtime)
	@set -eu; case "$(if $(filter 1,$(words $(ML_TEST_TAIL))),$(if $(filter 0,$(ML_TEST_TAIL)),0,$(if $(filter 1,$(ML_TEST_TAIL)),1,invalid)),invalid)" in 0|1) ;; *) echo "ERROR: ML_TEST_TAIL must be 0 or 1" >&2; exit 2 ;; esac
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/ml/run_ml_tests.aln $(if $(filter file,$(origin ML_TEST_TAIL)),,--tail $(ML_TEST_TAIL) )--fast --jobs $(ML_TEST_JOBS) $(ML_TEST_ARGS) $(ML_TEST_SUITE)
	@set -eu; case "$(if $(filter 1,$(words $(ML_TEST_TAIL))),$(if $(filter 0,$(ML_TEST_TAIL)),0,$(if $(filter 1,$(ML_TEST_TAIL)),1,invalid)),invalid)" in \
		0) echo "[INFO] test-ml-cpu: skipping trailing checks (ML_TEST_TAIL=0)" ;; \
		1) \
			$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
			build/alien-run --lib-dir lib --lib-dir bench/ml/xform --lib-dir tests/ml/xform tests/ml/xform/run_decode_xform_test.aln; \
			build/alien-run --lib-dir lib --lib-dir bench/ml/llm --lib-dir tests/ml/llm tests/ml/llm/gpt_oss_tokenize_test.aln; \
			out=$$(build/alien --lib-dir lib -O1 --file tests/ml/llm/m15_model_detect_and_size_test.aln --run main 2>&1) || { printf '%s\n' "$$out"; exit 1; }; \
			printf '%s\n' "$$out" | grep -v '^\[PASS\]' || true; \
			printf '%s\n' "$$out" | grep -q '^M15_MODEL_DETECT_AND_SIZE_PASSED$$' || { echo "ERROR: m15 model detect & size suite failed" >&2; exit 1; }; \
			build/alien-run --lib-dir lib tools/scripts/check-ml-rt-size.aln --check $(if $(filter 1,$(ML_RT_PACK_PTX)),--require-packed); \
			$(PURE_ALN_GPU_RUN_SH); \
			;; \
		*) echo "ERROR: ML_TEST_TAIL must be 0 or 1" >&2; exit 2 ;; \
	esac

.PHONY: check-pure-aln-gpu
check-pure-aln-gpu: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; $(PURE_ALN_GPU_RUN_SH)

# Alien-ML mobile runtime (ml_mobile, docs/designs/ml/alien-ml-mobile-design.md): the AMPK executor's C11 objects for
# the host. -fno-lto keeps the FP-environment boundary of Section 5.1 a real call boundary, and every unit
# builds with contraction and fast math off (mandatory: Clang's -ffp-contract=fast
# overrides the in-file pragmas); Typed Alien-S writes the FP control registers of the bracket. AArch64
# hosts pin baseline ARMv8-A, and ARMv8.2-A plus DotProd for the DotProd tier unit only; Apple clang also needs
# -mcpu=generic because its driver keeps the Apple CPU, with DotProd, when only -march is given (Section 7.1).
MLM_DIR := ext/ml_mobile
MLM_BUILD := build/ml_mobile
MLM_FS_TARGET := $(if $(filter aarch64 arm64,$(HOST_ARCH)),aarch64-none,$(if $(filter x86_64 amd64,$(HOST_ARCH)),x86-64-none,unsupported))
# Runtime archive supports Linux (x86_64/aarch64) and Apple Silicon macOS (DARWIN_HOST=Darwin-arm64);
# Intel macOS (Darwin-x86_64) and unknown host OS/arch are rejected fail-closed via MLM_HOST_ERR / check-ampk-host.
MLM_HOST_ERR := $(if $(filter unsupported,$(MLM_FS_TARGET)),ml-mobile-runtime unsupported host arch: $(HOST_ARCH),$(if $(filter Darwin,$(HOST_OS)),$(if $(DARWIN_HOST),,ml-mobile-runtime does not support Intel macOS (Darwin-$(HOST_ARCH)); supported hosts are Linux (x86_64/aarch64) and Apple Silicon macOS (Darwin-arm64)),$(if $(filter Linux,$(HOST_OS)),,ml-mobile-runtime unsupported host OS: $(HOST_OS); supported hosts are Linux (x86_64/aarch64) and Apple Silicon macOS (Darwin-arm64))))
MLM_FS_FORMAT := $(if $(DARWIN_HOST),macho64,elf64)
MLM_FP_TARGET := $(if $(DARWIN_HOST),aarch64-apple-darwin,$(MLM_FS_TARGET))
MLM_TYPED_UNITS := cpu-tiers pool pool_host
MLM_FS_MINOS := $(if $(DARWIN_HOST),--platform macos --minos $(MACOS_MINOS),)
MLM_WT_TARGET := $(if $(DARWIN_HOST),aarch64-apple-none,$(MLM_FS_TARGET))
# The tokenizer is one unit: context, validation and BPE, then the piece scanner, then the special-token passes.
MLM_TOK_SRCS := $(MLM_DIR)/leaves/ampk_tok_e9_s.als $(MLM_DIR)/leaves/ampk_tokenize_view_s.als $(MLM_DIR)/ampk_tok_s.als
MLM_WT_SRCS := $(MLM_BUILD)/ampk_tok_s.als $(MLM_DIR)/ampk_xxh64_e11_s.als
MLM_ATTN_SRC := $(MLM_DIR)/leaves/ampk_ops_full_attn_s.als
MLM_FENV_SRC := $(MLM_DIR)/runtime/ampk_fenv_$(if $(filter x86-64-none,$(MLM_FS_TARGET)),x64,a64)_s.als
MLM_FENV_CALL_SRC := $(MLM_DIR)/runtime/ampk_fenv_call_s.als
MLM_NATIVE_TYPED := metal_e3
MLM_OPEN_DIR := $(MLM_DIR)/open
MLM_OPEN_PROC_SRC := $(MLM_OPEN_DIR)/ampk_open_proc_s.als
# Audit ELF on every host and preserve dead-strip metadata when emitting Mach-O.
define MLM_TYPED_BUILD
	build/alien-run --lib-dir lib ext/ml/kernels/build_fs_leaf_obj.aln \
		--file $(1) --target $(MLM_FS_TARGET) --format $(MLM_FS_FORMAT) \
		$(MLM_FS_MINOS) --visibility hidden $(3) --out $(MLM_BUILD)/$(2).o
endef
MLM_ISA :=
ifeq ($(HOST_ARCH),aarch64)
MLM_ISA := -march=armv8-a -mno-outline-atomics
endif
ifeq ($(HOST_ARCH),arm64)
MLM_ISA := -mcpu=generic -march=armv8-a
endif
MLM_CFLAGS := -std=c11 -O2 -ffp-contract=off -fno-fast-math -fno-lto -Wall -Wextra -Werror
# One Typed Alien-S module: structural and META leaves, PLAN operation leaves, then the C ABI over both.
MLM_ABI_SRC := $(MLM_DIR)/ampk_validate_plan_s.als
MLM_VALIDATORS := $(MLM_DIR)/ampk_view_s.aln $(MLM_DIR)/ampk_plan_s.aln $(MLM_ABI_SRC)
# No cold C units remain, so the audited archive rule below builds none (Section 7.1). The Wasm32 tiers need
# no unit either, since a native archive links neither and a Wasm32 module gets its kernels and table from
# wasm/build_wasm.aln.
MLM_COLD_UNITS :=
# Match the freestanding leaves: cold C adapters return status codes and do not need asynchronous stack traces.
MLM_COLD_FLAGS := -Oz -fno-asynchronous-unwind-tables
MLM_TEST_JOBS ?= 4
MLM_TEST_ARGS ?= --full
.PHONY: verify-diffusion check-diffusion test-ml-diffusion-synth
verify-diffusion: build/alien-compiler build/alien build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/diffusion/DiffusionProofs.lean; \
	if [ -x build/ml-diffusion-host/test_aln_wave1 ] && [ ! ext/ml/diffusion/diff_slab.aln -nt build/ml-diffusion-host/test_aln_wave1 ]; then \
	  TMP_OL=$$(mktemp -d); trap 'rm -rf "$$TMP_OL"' EXIT; \
	  lean -o "$$TMP_OL/DiffusionProofs.olean" bench/verify/diffusion/DiffusionProofs.lean; \
	  LEAN_PATH="$$TMP_OL" lean ext/ml/diffusion/DiffusionEvalDriver.lean > "$$TMP_OL/lean_slab.txt"; \
	  build/ml-diffusion-host/test_aln_wave1 dump-slab > "$$TMP_OL/aln_slab.txt"; \
	  diff -u "$$TMP_OL/lean_slab.txt" "$$TMP_OL/aln_slab.txt"; \
	  echo "[OK] Lean 4 == Pure-Alien diff_slab.aln byte-for-byte match (6/6 cases)"; \
	else \
	  echo "[SKIP] diff_slab.aln differential check (run 'make check-diffusion' to build/run host tests)"; \
	fi

HOST_CXX ?= clang++

test-ml-diffusion-synth: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir bench/ml/diffusion --lib-dir tests/ml/diffusion tests/ml/diffusion/bench_h100_synthetic_test.aln

check-diffusion: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib --lib-dir bench/ml/diffusion --lib-dir tests/ml/diffusion tests/ml/diffusion/verify_manifest_test.aln; \
	build/alien-run --lib-dir lib --lib-dir bench/ml/diffusion --lib-dir tests/ml/diffusion tests/ml/diffusion/bench_h100_synthetic_test.aln; \
	build/alien-run --lib-dir lib --lib-dir bench/ml/diffusion --lib-dir tests/ml/diffusion tests/ml/diffusion/convert_dit_safetensors_test.aln; \
	build/alien-run --lib-dir lib --lib-dir bench/ml/diffusion --lib-dir tests/ml/diffusion tests/ml/diffusion/bench_abba_test.aln; \
	if command -v cc >/dev/null 2>&1; then \
	  $(MAKE) -C ext/ml/diffusion test-host test-aln test-interpose; \
	  ./build/alien-run --lib-dir lib tests/ml/llm/m36_diffusion_cuda_pure_aln_test.aln; \
	else \
	  echo "[SKIP] check-diffusion host/aln/m36: cc not found in PATH"; \
	fi; \
	if command -v lean >/dev/null 2>&1; then \
	  $(MAKE) --no-print-directory verify-diffusion; \
	else \
	  echo "[SKIP] check-diffusion Lean 4 proofs: lean not found in PATH"; \
	fi; \
	echo "[OK] check-diffusion finished"
.PHONY: ml-mobile-runtime test-ml-mobile verify-ml-mobile check-ampk-host
check-ampk-host:
	@if [ -n "$(MLM_HOST_ERR)" ]; then echo "ERROR: $(MLM_HOST_ERR)" >&2; exit 1; fi

ml-mobile-runtime: $(MLM_BUILD)/libampk.a $(MLM_BUILD)/include/module.modulemap

# The public header and its modulemap, emitted by the compiler from the Typed Alien-S declarations rather
# than written by hand. The header is portable, so this one copy serves the native, Apple, Android and
# Wasm32 consumers. Builds that run without make call the same script, whose renames are atomic and whose
# anchor object stays in a temporary directory, so no reader sees a half-written header. The header rule
# carries that one command, because one script run writes both files. The modulemap depends on the header,
# so asking Make for both in parallel still runs the script once. Its recipe also covers a modulemap that
# someone deleted while the header stayed current, where a bare existence check could only fail: it reruns
# the same script command directly. The recipe names no recursive Make and deletes nothing, because Make
# runs a recipe that mentions a recursive invocation even under -n and -q, and a read-only question must
# never touch the header. The shell prints the recovery command itself, so the build log shows a script
# run only when one happens. The script leaves an identical file alone, which keeps a suite's re-emit
# from making the archive look stale; Make stamps both outputs when its own rule runs, though, since
# otherwise a newer prerequisite would leave the header perpetually out of date and the modulemap older
# than the header it depends on. A standalone re-emit can also leave the modulemap behind a replaced
# header, so its recipe stamps an existing modulemap instead of doing nothing and leaving Make stuck.
MLM_AMPK_HEADER_CMD = build/alien-run --lib-dir lib $(MLM_DIR)/build_public_abi.aln $(MLM_BUILD)/include
$(MLM_BUILD)/include/ampk.h: $(MLM_DIR)/ampk_public_abi_s.als $(MLM_DIR)/build_public_abi.aln \
	build/alien build/alien-run Makefile
	$(MLM_AMPK_HEADER_CMD)
	touch $(MLM_BUILD)/include/ampk.h $(MLM_BUILD)/include/module.modulemap
$(MLM_BUILD)/include/module.modulemap: $(MLM_BUILD)/include/ampk.h
	@if [ ! -f "$@" ]; then set -x; mkdir -p $(MLM_BUILD)/include; $(MLM_AMPK_HEADER_CMD); else touch "$@"; fi

# Audit the combined validator module before adding it to the runtime archive.
$(MLM_BUILD)/ampk_validate_plan_s.o: $(MLM_VALIDATORS) ext/ml/kernels/build_fs_leaf_obj.aln build/alien build/alien-ir-verify build/alien-run Makefile
	@if [ -n "$(MLM_HOST_ERR)" ]; then echo "ERROR: $(MLM_HOST_ERR)" >&2; exit 1; fi
	mkdir -p $(@D)
	cat $(MLM_VALIDATORS) > $(@:.o=.als)
	build/alien-run --lib-dir lib ext/ml/kernels/build_fs_leaf_obj.aln --src $(@:.o=.als) \
		--quoted-def xa-mlm-view-src,xa-mlm-ops-src,xa-mlm-abi-src --target $(MLM_FS_TARGET) --format $(MLM_FS_FORMAT) \
		$(MLM_FS_MINOS) --visibility hidden --optimize-size --out $@

$(MLM_BUILD)/ampk_tok_s.als: $(MLM_TOK_SRCS)
	mkdir -p $(@D)
	cat $(MLM_TOK_SRCS) > $@

$(MLM_BUILD)/ampk_scalar_s.o: $(if $(MLM_HOST_ERR),check-ampk-host) \
	$(MLM_DIR)/build_scalar.aln $(MLM_DIR)/ampk_i8mm_macho.aln $(MLM_DIR)/ampk_scalar_s.als \
	$(MLM_DIR)/ampk_tier_scalar_s.als $(wildcard $(MLM_DIR)/neon/*.als) \
	build/alien build/alien-ir-verify build/alien-run Makefile
	@if [ -n "$(MLM_HOST_ERR)" ]; then echo "ERROR: $(MLM_HOST_ERR)" >&2; exit 1; fi
	mkdir -p $(MLM_BUILD)
	build/alien-run --lib-dir lib $(MLM_DIR)/build_scalar.aln $(MLM_FP_TARGET) $@ \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),)

$(MLM_BUILD)/libampk.a: $(if $(MLM_HOST_ERR),check-ampk-host) $(MLM_COLD_UNITS:%=$(MLM_DIR)/%.c) \
	$(MLM_FENV_SRC) $(MLM_FENV_CALL_SRC) \
	$(MLM_BUILD)/include/ampk.h \
	$(MLM_NATIVE_TYPED:%=$(MLM_DIR)/ampk_%_s.als) $(MLM_OPEN_PROC_SRC) $(addprefix $(MLM_OPEN_DIR)/,ampk_open_layout_s.als ampk_open_s.als ampk_host_s.als) \
	$(addprefix $(MLM_OPEN_DIR)/,build_open_host.aln ampk_open_api_s.als ampk_open_host_s.als ampk_open_linux_s.als ampk_open_macos_s.als) \
	$(MLM_BUILD)/ampk_validate_plan_s.o $(wildcard $(MLM_DIR)/runtime/ampk_run_*.als) $(MLM_DIR)/runtime/build_run.aln $(MLM_BUILD)/ampk_scalar_s.o \
	$(MLM_DIR)/ampk_sample_s.als $(MLM_DIR)/ampk_ops_speech_s.als $(MLM_DIR)/ampk_ops_vision_s.als $(wildcard $(MLM_DIR)/text/*) \
	$(MLM_DIR)/ampk_ffi_state_s.als $(MLM_DIR)/build_ffi_state.aln $(MLM_DIR)/ampk_tok_api_s.als $(MLM_DIR)/build_tok_api.aln \
	$(MLM_DIR)/runtime/ampk_cpu_tiers_s.als $(MLM_DIR)/runtime/ampk_cpu_s.als $(MLM_DIR)/runtime/build_cpu.aln \
	$(MLM_DIR)/ampk_pool_s.als $(MLM_DIR)/runtime/build_pool.aln \
	$(MLM_DIR)/runtime/ampk_pool_host_s.als $(MLM_DIR)/runtime/build_pool_host.aln \
	$(MLM_DIR)/ampk_math_e10_s.als $(MLM_DIR)/ampk_metal_meta_s.als $(MLM_ATTN_SRC) $(MLM_WT_SRCS) $(MLM_DIR)/ampk_whisper_s.als \
	ext/ml/kernels/build_fs_leaf_obj.aln build/alien build/alien-ir-verify build/alien-run Makefile
	@if [ -n "$(MLM_HOST_ERR)" ]; then echo "ERROR: $(MLM_HOST_ERR)" >&2; exit 1; fi
	mkdir -p $(MLM_BUILD)
	COLD_F="$(MLM_COLD_FLAGS)"; echo 'int x;' | $(CC) -x c $$COLD_F -c - -o /dev/null 2>/dev/null || COLD_F=-Os; for u in $(MLM_COLD_UNITS); do $(CC) $(MLM_CFLAGS) $$COLD_F $(MLM_ISA) -I$(MLM_BUILD)/include -c $(MLM_DIR)/$$u.c -o $(MLM_BUILD)/$$u.o || exit 1; done
	build/alien --alien-s --allow-fp-simd --target $(MLM_FP_TARGET) --hidden -Os --verify-ir \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),) --file $(MLM_FENV_SRC) --out-obj $(MLM_BUILD)/ampk_fenv_s.o
	build/alien --alien-s --allow-extern-c --target $(MLM_FP_TARGET) --hidden -Os --verify-ir \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),) --file $(MLM_FENV_CALL_SRC) --out-obj $(MLM_BUILD)/ampk_fenv_call_s.o
	$(call MLM_TYPED_BUILD,$(MLM_OPEN_DIR)/ampk_open_layout_s.als,open_native_fits,--optimize-size)
	$(call MLM_TYPED_BUILD,$(MLM_OPEN_PROC_SRC),open_native_proc,--optimize-size)
	$(call MLM_TYPED_BUILD,$(MLM_OPEN_DIR)/ampk_open_s.als,ampk_open_s,--optimize-size)
	build/alien-run --lib-dir lib $(MLM_OPEN_DIR)/build_open_host.aln $(MLM_FP_TARGET) $(MLM_BUILD)/ampk_open_api_s.o \
		$(MLM_BUILD)/ampk_open_host_s.o $(MLM_BUILD)/ampk_open_os_s.o $(if $(DARWIN_HOST),--minos $(MACOS_MINOS),)
	build/alien-run --lib-dir lib ext/ml/kernels/build_fs_leaf_obj.aln --src $(MLM_DIR)/ampk_metal_meta_s.als \
		--quoted-def $(if $(DARWIN_HOST),xa-mlm-metal-apple-src,xa-mlm-metal-meta-src) --target $(MLM_FS_TARGET) --format $(MLM_FS_FORMAT) \
		$(MLM_FS_MINOS) --visibility hidden --optimize-size --out $(MLM_BUILD)/metal_meta_native.o
	$(call MLM_TYPED_BUILD,$(MLM_DIR)/ampk_metal_e3_s.als,metal_e3_native)
	$(call MLM_TYPED_BUILD,$(MLM_OPEN_DIR)/ampk_host_s.als,host_e3_native)
	build/alien --alien-s --allow-fp-simd --target $(MLM_FP_TARGET) --hidden -Os --verify-ir \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),) --file $(MLM_DIR)/ampk_sample_s.als --out-obj $(MLM_BUILD)/sample_e10_native.o
	build/alien-run --lib-dir lib ext/ml/kernels/build_fs_leaf_obj.aln --file $(MLM_DIR)/ampk_ops_vision_s.als \
		--target $(MLM_FS_TARGET) --format $(MLM_FS_FORMAT) \
		$(MLM_FS_MINOS) --visibility hidden --optimize-size --allow-fp-simd --out $(MLM_BUILD)/ampk_ops_vision_s.o
	build/alien --alien-s --allow-fp-simd --target $(MLM_FP_TARGET) --hidden -Os --verify-ir \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),) --file $(MLM_DIR)/ampk_ops_speech_s.als --out-obj $(MLM_BUILD)/ampk_ops_speech_s.o
	build/alien-run --lib-dir lib $(MLM_DIR)/text/build_text.aln $(MLM_FP_TARGET) $(MLM_BUILD)/ampk_ops_text_s.o \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),)
	build/alien-run --lib-dir lib $(MLM_DIR)/text/build_text_host.aln $(MLM_FP_TARGET) $(MLM_BUILD)/ampk_text_call_s.o \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),)
	build/alien-run --lib-dir lib $(MLM_DIR)/text/build_text_host.aln $(MLM_FP_TARGET) $(MLM_BUILD)/ampk_text_host_s.o \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),)
	build/alien-run --lib-dir lib $(MLM_DIR)/build_ffi_state.aln $(MLM_WT_TARGET) $(MLM_BUILD)/ampk_ffi_state_s.o \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),)
	build/alien-run --lib-dir lib $(MLM_DIR)/build_tok_api.aln $(MLM_WT_TARGET) $(MLM_BUILD)/tok_api.o \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),)
	build/alien-run --lib-dir lib $(MLM_DIR)/runtime/build_cpu.aln $(MLM_WT_TARGET) $(MLM_BUILD)/cpu-tiers.o \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),)
	build/alien-run --lib-dir lib $(MLM_DIR)/runtime/build_pool.aln $(MLM_WT_TARGET) $(MLM_BUILD)/pool.o \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),)
	build/alien-run --lib-dir lib $(MLM_DIR)/runtime/build_pool_host.aln $(MLM_WT_TARGET) $(MLM_BUILD)/pool_host.o \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),)
	build/alien --alien-s --allow-fp-simd --target $(MLM_FP_TARGET) --hidden -Os --verify-ir \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),) --file $(MLM_DIR)/ampk_math_e10_s.als --out-obj $(MLM_BUILD)/math_e10_native.o
	build/alien --alien-s --allow-fp-simd --target $(MLM_WT_TARGET) --hidden -Os --verify-ir \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),) --file $(MLM_DIR)/ampk_whisper_s.als --out-obj $(MLM_BUILD)/ampk_whisper_s.o
	build/alien --alien-s --allow-fp-simd --allow-bounded-recursion --max-stack-bytes 768 --target $(MLM_FP_TARGET) --hidden -O2 \
		--verify-ir $(if $(DARWIN_HOST),--minos $(MACOS_MINOS),) \
		--file $(MLM_ATTN_SRC) --out-obj $(MLM_BUILD)/ampk_ops_full_attn_s.o
	for src in $(MLM_WT_SRCS); do \
		u=$${src##*/ampk_}; u=$${u%_s.als}; \
		build/alien --alien-s --target $(MLM_WT_TARGET) --hidden -Os --verify-ir \
			$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),) --file "$$src" \
			--out-obj $(MLM_BUILD)/$${u%_*}_native.o || exit 1; \
	done
	build/alien-run --lib-dir lib $(MLM_DIR)/runtime/build_run.aln $(MLM_WT_TARGET) full $(MLM_BUILD) \
		$(if $(DARWIN_HOST),--minos $(MACOS_MINOS),)
	rm -f $@
	$(AR) rcs $@ $(MLM_COLD_UNITS:%=$(MLM_BUILD)/%.o) \
		$(MLM_BUILD)/ampk_fenv_s.o $(MLM_BUILD)/ampk_fenv_call_s.o \
		$(MLM_BUILD)/open_native_fits.o $(MLM_BUILD)/open_native_proc.o $(MLM_BUILD)/metal_meta_native.o \
		$(MLM_BUILD)/metal_e3_native.o $(MLM_BUILD)/host_e3_native.o $(MLM_BUILD)/ampk_validate_plan_s.o \
		$(MLM_BUILD)/ampk_run.o $(MLM_BUILD)/ampk_run_static.o $(MLM_BUILD)/ampk_run_hash.o $(MLM_BUILD)/ampk_run_s.o \
		$(if $(DARWIN_HOST),$(MLM_BUILD)/ampk_run_no_metal.o) $(MLM_BUILD)/ampk_scalar_s.o $(MLM_BUILD)/sample_e10_native.o $(MLM_BUILD)/ampk_ops_speech_s.o $(MLM_BUILD)/ampk_ops_vision_s.o $(MLM_BUILD)/ampk_ops_text_s.o \
		$(MLM_BUILD)/ampk_text_call_s.o $(MLM_BUILD)/ampk_text_host_s.o \
		$(MLM_BUILD)/ampk_ffi_state_s.o $(MLM_BUILD)/ampk_open_s.o \
		$(MLM_BUILD)/ampk_open_api_s.o $(MLM_BUILD)/ampk_open_host_s.o $(MLM_BUILD)/ampk_open_os_s.o \
		$(MLM_TYPED_UNITS:%=$(MLM_BUILD)/%.o) $(MLM_BUILD)/math_e10_native.o $(MLM_BUILD)/ampk_ops_full_attn_s.o \
		$(MLM_BUILD)/tok_native.o $(MLM_BUILD)/tok_api.o $(MLM_BUILD)/ampk_whisper_s.o $(MLM_BUILD)/xxh64_native.o

# Run the Alien-ML mobile (ml_mobile) domain gate: every suite of tests/ml_mobile/manifest.txt in parallel
# (manifest, strict pure builds, alien-fmt, size caps, bit-exact kernels, build audits, container). MLM_TEST_ARGS=--fast
# builds -O2 only. AArch64 runs need qemu-aarch64 and ld.lld (or LLD=path), wasm32 runs wasm-ld (or WASM_LD),
# and the AArch64 decoded-object canaries llvm-objdump (or LLVM_OBJDUMP) on non-AArch64 hosts.
test-ml-mobile: build/alien-compiler build/alien build/alien-ir-verify build/alien-run build/alien-fmt
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; TD=$$(mktemp -d); trap 'rm -rf "$$TD"' EXIT; trap 'exit 1' HUP INT TERM; build/alien-run --lib-dir lib --lib-dir tools/scripts tests/ml_mobile/run_ml_mobile_tests.aln $(MLM_TEST_ARGS) --jobs $(MLM_TEST_JOBS) "$$TD"

# Run the Lean 4 formal-verification gate for ml_mobile (docs/designs/ml/alien-ml-mobile-design.md, Section 10.1 & Appendix B):
# checks zero-lean byte-exact alien-lean extraction freshness, 3-tier .pins provenance + live differential vectors,
# pinned Lean 4.36.0 version + commit, run_verify.aln --verify-acr-file (0 sorry, standard axioms only, public
# theorem count equality), SHA-256 closures for 132 obligations including native bridges, and 18 self-tests.
# Lean is mandatory. Require Clang and ld.lld for MLM_REQUIRE_NATIVE=1, lean-verify CI or a detected pair.
verify-ml-mobile: build/alien-compiler build/alien build/alien-run build/alien-lean
	@PATH="$(TOOL_PATH)"; command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }
	@set -eu; PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib bench/verify/ml_mobile/check-ml-mobile-extraction.aln --self-test; \
	./bench/verify/ml_mobile/check-ml-mobile-vectors.aln --check
	@set -eu; PATH="$(TOOL_PATH)"; \
	native=$$(./bench/verify/ml_mobile/check-ml-mobile-vectors.aln --native-flag); \
	case "$$native" in ''|--require-native) ;; *) exit 1 ;; esac; \
	./bench/verify/ml_mobile/check-ml-mobile-vectors.aln --self-test $$native; \
	replay=; if [ "$$(uname -sm)" = 'Linux x86_64' ]; then replay=--require-replay; fi; \
	build/alien-run --lib-dir lib bench/verify/ml_mobile/check_manifest.aln $$native $$replay \
	  bench/verify/ml_mobile/MlMobileQuantTypedExtracted.lean \
	  bench/verify/ml_mobile/MlMobileLayoutTypedExtracted.lean \
	  bench/verify/ml_mobile/MlMobileControlTypedExtracted.lean \
	  bench/verify/ml_mobile/MlMobilePlanTypedExtracted.lean \
	  bench/verify/ml_mobile/MlMobileVisionTypedExtracted.lean \
	  bench/verify/ml_mobile/MlMobileQuantProofs.lean \
	  bench/verify/ml_mobile/MlMobileLayoutProofs.lean \
	  bench/verify/ml_mobile/MlMobileControlProofs.lean \
	  bench/verify/ml_mobile/MlMobilePlanProofs.lean \
	  bench/verify/ml_mobile/MlMobileVisionTypedProofs.lean

# Run C11 sanitizer gate (-Wall -Wextra -Werror + ASan+UBSan, trapping UBSan, and Valgrind on stage0_vm.c, AlienTouch core & ml_mobile units).
SAN_STRICT_FLAG ?=
test-sanitizers: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/tooling/run_sanitizers_test.aln $(SAN_STRICT_FLAG)

# Run the multi-core parity suite: exact results across worker widths, fault controls and a watchdog control.
# Options: MULTICORE_ARGS='--stress | --scaling-check | --jobs N'; ALIEN_MC_SEED=<n> selects other inputs.
# The suite is one process group with one temporary root. Exit, timeout or Ctrl-C stops the group and removes the root.
.PHONY: test-multicore
test-multicore: build/alien-compiler build/alien build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	limit=$$(command -v timeout || command -v gtimeout) || { echo "ERROR: GNU timeout or gtimeout not found" >&2; exit 1; }; \
	root=; trap 'set +u; [ -z "$$!" ] || kill -s KILL -- "-$$!" 2>/dev/null || :; [ -z "$$root" ] || rm -rf -- "$$root" || { sleep 1; rm -rf -- "$$root"; }' EXIT; \
	trap 'set +u; [ -z "$$!" ] || kill "$$!" 2>/dev/null || :; exit 1' HUP INT TERM; \
	root=$$(mktemp -d "$${TMPDIR:-/tmp}/mc-parity.XXXXXX"); \
	TMPDIR="$$root" "$$limit" --kill-after=5 240 build/alien-run --lib-dir lib tests/multicore/run_multicore_tests.aln $(MULTICORE_ARGS) & \
	wait "$$!"

# Run the opt-in ACR (Alien Concurrent Runtime) x86-64 test, fairness ablation, parity & scale suite.
# Override ACR_STRICT_FLAG=--strict to also fail on optional host-tool sub-check skips (e.g. gdb, OpenSSL 3.5+).
ACR_STRICT_FLAG ?= --strict-stages
ACR_RUN_PERF ?= 1
test-acr: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/acr/run-acr-tests.aln $(ACR_STRICT_FLAG)
	@if [ "$(ACR_RUN_PERF)" = "1" ]; then set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/acr/t_perf_acr_compile.aln; fi

# Verify all Lean 4 formal proofs for ACR runtime protocols, Raft safety, and CRDT convergence (0 sorry/axiom)
# `run_verify.aln --verify-acr-file` runs the static proof gate on each ACR proof file (forbidden tokens,
# import/attribute/set_option allowlists, no macros), then `lean -DwarningAsError=true`, which must exit 0.
# Every public theorem across all 35 files is axiom-audited with `#print axioms` (inline or appended by the gate),
# and Lean must print exactly those axiom reports, with only propext/Classical.choice/Quot.sound and no other line.
VERIFY_JOBS ?= 16
# Run Layer A OpenTelemetry compiler, verifier, and XAO linker regression suite.
test-otel-compiler: build/alien-compiler build/alien build/alien-link build/alien-eval build/alien-verify build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	ALIEN_SCRIPT_NO_CACHE=1 build/alien-run --lib-dir lib tests/otel/otel_wave1_compiler_test.aln

# Run Layer A OpenTelemetry runtime, span ring, clock PAL, and --lib C-host lifecycle suites.
test-otel-runtime: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	ALIEN_SCRIPT_NO_CACHE=1 build/alien-run --lib-dir lib tests/otel/otel_wave2_runtime_test.aln; \
	ALIEN_SCRIPT_NO_CACHE=1 build/alien-run --lib-dir lib tests/otel/otel_ring_test.aln; \
	ALIEN_SCRIPT_NO_CACHE=1 build/alien-run --lib-dir lib tests/otel/clock_pal_test.aln; \
	ALIEN_SCRIPT_NO_CACHE=1 build/alien-run --lib-dir lib tests/otel/lib_lifecycle_test.aln

# Run OpenTelemetry core unit tests (-O1/-O2 under --caps none --strict-types), Wave 3 SDK, and Wave 4 OTLP/gRPC E2E suites.
test-otel: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	OTEL_TMP=$$(mktemp -d); trap 'rm -rf "$$OTEL_TMP"' EXIT; \
	./build/alien --lib-dir lib --caps none --strict-types -O1 --file tests/otel/otel_core_test.aln --bin "$$OTEL_TMP/otel_core_o1"; \
	O1_OUT=$$("$$OTEL_TMP/otel_core_o1" --call main --args '()'); \
	printf '%s\n' "$$O1_OUT"; [ "$$(printf '%s\n' "$$O1_OUT" | tail -n 1)" = "0" ]; \
	./build/alien --lib-dir lib --caps none --strict-types -O2 --file tests/otel/otel_core_test.aln --bin "$$OTEL_TMP/otel_core_o2"; \
	O2_OUT=$$("$$OTEL_TMP/otel_core_o2" --call main --args '()'); \
	printf '%s\n' "$$O2_OUT"; [ "$$(printf '%s\n' "$$O2_OUT" | tail -n 1)" = "0" ]; \
	echo "[OK] test-otel: otel_core_test passed (-O1 and -O2)"; \
	for opt in -O1 -O2; do \
		GUARD_OUT=$$(./build/alien --lib-dir lib --caps none --strict-types $$opt --file tests/otel/raw_guard_boundary_test.aln --run main); \
		[ "$$(printf '%s\n' "$$GUARD_OUT" | tail -n 1)" = '"PASS raw_guard_boundary_test 1078 checks"' ] || { printf '%s\n' "$$GUARD_OUT" >&2; exit 1; }; \
	done; \
	echo "[OK] test-otel: raw_guard_boundary_test passed (-O1 and -O2)"; \
	for O in 1 2; do \
		./build/alien --lib-dir lib --caps none --strict-types -O$$O --file tests/otel/otel_domain_test.aln --bin "$$OTEL_TMP/otel_domain"; \
		DOMAIN_OUT=$$("$$OTEL_TMP/otel_domain" --call main --args '()'); \
		[ "$$(printf '%s\n' "$$DOMAIN_OUT" | tail -n 1)" = "0" ]; \
	done; \
	echo "[OK] test-otel: otel_domain_test passed (-O1 and -O2)"; \
	ALIEN_SCRIPT_NO_CACHE=1 build/alien-run --lib-dir lib tests/otel/otel_wave3_sdk_test.aln; \
	ALIEN_SCRIPT_NO_CACHE=1 build/alien-run --lib-dir lib tests/otel/otlp_grpc_test.aln

# Run the H5 Proof-Safe PGO verification suite (T1-T6: zero-delta, fail-closed, verifier layers, marks, layout & converter).
test-pgo: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/pgo/run_pgo_tests.aln

# Verify the Init-only OpenTelemetry Lean proof suites under bench/verify/otel/, with a fresh extraction and the production
# mutant gate for the header guard that otel.proto_wire calls (OtelRawGuardProofs.lean).
verify-otel: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-run --lib-dir lib --build-only bench/verify/run_verify.aln >/dev/null; \
	printf '%s\n' \
		bench/verify/otel/OtelContextProofs.lean \
		bench/verify/otel/OtelSamplerProofs.lean \
		bench/verify/otel/OtelProtoProofs.lean \
		bench/verify/otel/OtelRingModel.lean \
		bench/verify/otel/OtelRawGuardProofs.lean \
		| xargs -d '\n' -P "$(VERIFY_JOBS)" -I{} sh -c 'echo "[verify-otel] $$1"; ./bench/verify/run_verify.aln --verify-acr-file "$$1" || { echo "ERROR: proof gate rejected $$1" >&2; exit 255; }' _ {}
	@set -eu; PATH="$(TOOL_PATH)"; \
	./bench/verify/app_bind/check-app-bind-extraction.aln --suite otel-raw --check; \
	./bench/verify/app_bind/check-app-bind-extraction.aln --suite otel-raw --mutants --jobs "$(VERIFY_JOBS)"

# Verify the Init-only AlienMoE Lean 4.36.0 proof suites under bench/verify/moe/.
verify-moe: build/alien-compiler build/alien build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-run --lib-dir lib --build-only bench/verify/run_verify.aln >/dev/null; \
	printf '%s\n' \
		bench/verify/moe/MoeRouterProofs.lean \
		bench/verify/moe/MoeDispatchProofs.lean \
		bench/verify/moe/MoeTileProofs.lean \
		bench/verify/moe/MoeWorkspaceProofs.lean \
		| xargs -d '\n' -P "$(VERIFY_JOBS)" -I{} sh -c 'echo "[verify-moe] $$1"; ./bench/verify/run_verify.aln --verify-acr-file "$$1" || { echo "ERROR: proof gate rejected $$1" >&2; exit 255; }' _ {}

test-moe:
	@$(MAKE) -C ext/ml/moe test-moe

bench-moe:
	@$(MAKE) -C ext/ml/moe bench-moe

verify-acr: build/alien-compiler build/alien build/alien-lean build/alien-run
	@build/alien-run --lib-dir lib bench/verify/acr/check-chaselev-layout.aln
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	for req in A64PreemptSafe AcrCrdtExtracted AcrCrdtProof AcrH2FlowExtracted AcrH2FlowProof AcrH3FrameExtracted AcrH3FrameProof AcrHttpLineExtracted AcrHttpLineProof AcrProtocols AcrQuicRulesExtracted AcrQuicRulesProof AcrRaftExtracted AcrRaftProof AcrSessionExtracted AcrSessionProof AcrSupervisorExtracted AcrSupervisorProof AdaptiveNurseryEpollH3Safety ChaseLevDequeSafety CrdtSec DirectHandoff DirtyIoOffloadSafety GcSemiSpaceSafety LifecycleWave2Safety PreemptSafe QuicH2Safety RaftSafety RaftWalMembershipSafety SessionSafety SlabDetachment TemplateDeltaLaneSafety TreeShakePoolSafety UringPbufSafety UringSendZcSafety; do \
		[ -f "bench/verify/acr/$$req.lean" ] || { echo "ERROR: missing bench/verify/acr/$$req.lean" >&2; exit 1; }; \
	done; \
	ls bench/verify/acr/*.lean >/dev/null 2>&1 || { echo "ERROR: no bench/verify/acr/*.lean files found" >&2; exit 1; }; \
	build/alien-run --lib-dir lib --build-only bench/verify/run_verify.aln >/dev/null; \
	printf '%s\n' bench/verify/acr/*.lean | xargs -d '\n' -P "$(VERIFY_JOBS)" -I{} sh -c 'echo "[verify-acr] $$1"; ./bench/verify/run_verify.aln --verify-acr-file "$$1" || { echo "ERROR: proof gate rejected $$1" >&2; exit 255; }' _ {}
	@set -eu; PATH="$(TOOL_PATH)"; \
	./bench/verify/app_bind/check-acr-extraction.aln --check; \
	./bench/verify/app_bind/check-acr-extraction.aln --mutants --jobs "$(VERIFY_JOBS)"; \
	./bench/verify/app_bind/test-bind-gates.aln

# Resolve a verified Lean 4.36.0 executable without letting $HOME/.local/bin override a caller's pinned PATH.
define TV_LEAN_RESOLVE_SH
ORIG_PATH="$$PATH"; \
LEAN_EXE=""; \
if [ -n "$${LEAN:-}" ] && [ -x "$${LEAN}" ]; then LEAN_EXE="$${LEAN}"; fi; \
if [ -z "$$LEAN_EXE" ]; then \
	_cand="$$(PATH="$$ORIG_PATH" command -v lean 2>/dev/null || true)"; \
	if [ -n "$$_cand" ] && "$$_cand" --version 2>/dev/null | grep -Eq 'version 4\.36\.0(,|[[:space:]]|$$)'; then LEAN_EXE="$$_cand"; fi; \
fi; \
if [ -z "$$LEAN_EXE" ]; then \
	for _c in "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" "$$HOME/.local/lean4/bin/lean" "$$HOME/.elan/bin/lean" "$$HOME/.local/bin/lean"; do \
		if [ -x "$$_c" ] && "$$_c" --version 2>/dev/null | grep -Eq 'version 4\.36\.0(,|[[:space:]]|$$)'; then LEAN_EXE="$$_c"; break; fi; \
	done; \
fi; \
[ -n "$$LEAN_EXE" ] || { echo "ERROR: Lean 4.36.0 not found (pass LEAN=/path/to/lean or put Lean 4.36.0 on PATH)" >&2; exit 1; }; \
"$$LEAN_EXE" --version | grep -Eq 'version 4\.36\.0(,|[[:space:]]|$$)' || { echo "ERROR: TV gate requires exact Lean 4.36.0 (got: $$($$LEAN_EXE --version))" >&2; exit 1; }; \
PATH="$$(dirname "$$LEAN_EXE"):$(CURDIR)/build:$$ORIG_PATH:$$HOME/bin:$$HOME/.local/bin"; \
export TV_LEAN="$$LEAN_EXE"
endef

# Verify all Lean 4 Translation Validation proofs in bench/verify/tv/*.lean (Init-only, 0 sorry,
# zero custom axioms, zero native_decide, exact module allowlist, isolated LEAN_PATH, 100% #print axioms).
verify-tv: build/alien-compiler build/alien build/alien-run
	@set -eu; $(TV_LEAN_RESOLVE_SH); \
	build/alien-run --lib-dir lib --build-only bench/verify/run_verify.aln >/dev/null; \
	for f in \
		bench/verify/tv/TvSemantics.lean \
		bench/verify/tv/TvStage1.lean \
		bench/verify/tv/TvStage2.lean \
		bench/verify/tv/TvWasmDecode.lean \
		bench/verify/tv/TvStage3Wasm.lean \
		bench/verify/tv/TvElfObj.lean \
		bench/verify/tv/TvCompose.lean \
		bench/verify/tv/TvMutantsNeg.lean; do \
		[ -f "$$f" ] || { echo "ERROR: missing $$f" >&2; exit 1; }; \
		echo "[verify-tv] $$f"; \
		./bench/verify/run_verify.aln --lean "$$LEAN_EXE" --verify-acr-file "$$f" || { echo "ERROR: proof gate rejected $$f" >&2; exit 1; }; \
	done

# Run Alien Translation Validation suites (CLI/security matrix, 58-vector differential fidelity, Gate A+B negatives, Pilot Groups 1-4, --lib --out-obj certification & tamper suite).
# Standalone `make test-tv` is strictly fail-closed on Lean 4.36.0, GNU binutils, qemu-aarch64, and Node.js;
# independent suites run with bounded parallelism (`TEST_TV_JOBS ?= 4`), per-suite logs, skip reporting, and fail-closed exit aggregation.
# Queue order matters: `tv_cross_target_lib_test` is about a quarter of the work, so it starts first instead of running alone at
# the end, and suites with small Lean processes start next to it to keep the summed peak RSS down.
TEST_TV_JOBS ?= 4
test-tv: build/alien-compiler build/alien build/alien-tv build/alien-ir-verify build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); $(TV_LEAN_RESOLVE_SH); \
	TD=$$(mktemp -d); trap 'rm -rf "$$TD"' EXIT; \
	build/alien --verify-compile --tv-lean "$$LEAN_EXE" --tv-timeout 900 --lib --file tests/tv/oss_pure_leaf_lib.aln --out-obj "$$TD/warm.o" >/dev/null; \
	RC=0; SKIPS=0; NAMES="tv_cross_target_lib_test tv_real_lib_cert_test tv_lib_obj_test run_tv_negatives tv_lib_obj_tamper_test tv_lib_obj_f64_gt6_test run_tv_pilots tv_diff_fidelity_test tv_suite_test"; \
	printf '%s\n' $$NAMES | xargs -P "$(TEST_TV_JOBS)" -I {} sh -c 'build/alien-run --lib-dir lib "tests/tv/{}.aln" > "'"$$TD"'/{}.log" 2>&1; printf "%s\n" "$$?" > "'"$$TD"'/{}.rc"'; \
	for nm in $$NAMES; do \
		sr=$$(cat "$$TD/$${nm}.rc"); \
		echo "=== [test-tv] $$nm (rc=$$sr) ==="; cat "$$TD/$${nm}.log"; \
		if grep -q "PASSED-WITH-SKIPS" "$$TD/$${nm}.log"; then SKIPS=$$((SKIPS + 1)); fi; \
		if [ "$$sr" != 0 ]; then RC=$$sr; fi; \
	done; \
	if [ "$$RC" = 0 ] && [ "$$SKIPS" -gt 0 ]; then echo "=== [test-tv] SUMMARY: PASSED-WITH-SKIPS ($$SKIPS suite(s) had optional skips) ==="; fi; \
	exit "$$RC"

# Verify the six Init-only AlienMVC safety models with the same proof gate as verify-acr and verify-ml, and the
# extracted privacy chain: AlienPicPrivacyCert.lean is re-emitted from alienpic_privacy.aln by a driver built from a
# private temp snapshot (nothing is written into the source tree) and must match byte for byte; then
# `run_verify.aln --verify-acr-file` on it re-extracts PrivacyPolicyExtracted.lean from lib/privacy/policy.aln (any
# stale byte fails), and runs the full static gate, `lean -DwarningAsError=true` and a 1-to-1 `#print axioms` audit
# of every public theorem on all three files (PrivacyPolicyExtracted, PrivacySafety, AlienPicPrivacyCert).
# It also proves the redirect, nonce, changeset-gate and sync-cursor code of lib/mvc (MvcGuardProofs.lean and
# SyncCursorProofs.lean) over a fresh extraction and runs their production mutant gates.
verify-mvc: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-run --lib-dir lib --build-only bench/verify/run_verify.aln >/dev/null; \
	PV_TMP=$$(mktemp -d); MVC_PID=""; \
	trap 'if [ -n "$$MVC_PID" ]; then kill "$$MVC_PID" 2>/dev/null || true; wait "$$MVC_PID" 2>/dev/null || true; fi; rm -rf "$$PV_TMP"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/mvc/AlienMvcSafety.lean > "$$PV_TMP/mvc.log" 2>&1 & MVC_PID=$$!; \
	cp examples/alienpic/mvc/alienpic_privacy.aln examples/alienpic/mvc/alienpic_schema.aln examples/alienpic/mvc/alienpic_store.aln "$$PV_TMP/"; \
	printf '(import result :as res)\n(import alienpic_privacy :as apriv)\n(def main () -> i64 (!io !fs)\n  (match (apriv/ap-emit-privacy-lean-cert) ((res/Err e) (progn (print-err e) 1)) ((res/Ok s) (progn (write-file "%s/AlienPicPrivacyCert.lean" s) 0))))\n' "$$PV_TMP" > "$$PV_TMP/emit_cert.aln"; \
	./build/alien --file "$$PV_TMP/emit_cert.aln" --lib-dir lib --out-elf "$$PV_TMP/emit_cert" >/dev/null; \
	"$$PV_TMP/emit_cert" --call main >/dev/null; \
	cmp -s "$$PV_TMP/AlienPicPrivacyCert.lean" bench/verify/privacy/AlienPicPrivacyCert.lean || { echo "ERROR: bench/verify/privacy/AlienPicPrivacyCert.lean is stale vs alienpic_privacy.aln" >&2; exit 1; }; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/privacy/AlienPicPrivacyCert.lean; \
	MVC_RC=0; wait "$$MVC_PID" || MVC_RC=$$?; MVC_PID=""; cat "$$PV_TMP/mvc.log"; \
	[ "$$MVC_RC" = 0 ] || { echo "ERROR: proof gate rejected bench/verify/mvc/AlienMvcSafety.lean" >&2; exit 1; }; \
	build/alien-run --lib-dir lib --lib-dir bench/verify --lib-dir tests/alien_s bench/verify/privacy/test-privacy-mutants.aln --require-lean --jobs $(MUTANT_JOBS); \
	echo "[OK] Privacy extracted chain: PrivacyPolicyExtracted.lean (fresh) + PrivacySafety.lean + AlienPicPrivacyCert.lean (fresh), all public theorems axiom-audited, lean exit 0"
	@set -eu; PATH="$(TOOL_PATH)"; \
	for f in bench/verify/mvc/MvcGuardProofs.lean bench/verify/mvc/SyncCursorProofs.lean; do ./bench/verify/run_verify.aln --verify-acr-file "$$f"; done; \
	for s in mvc-guard mvc-sync; do \
		./bench/verify/bound/check-bound-callers.aln --suite $$s; \
		./bench/verify/bound/check-bound-extraction.aln --suite $$s --check; \
		./bench/verify/bound/check-bound-extraction.aln --suite $$s --mutants --jobs "$(VERIFY_JOBS)"; \
	done

# Verify the seven Init-only AlienWeb + AlienMVC Wave 6 safety models (W6-M1..W6-M7, docs/designs/web/alien-web-wave6-design.md
# §6.2) with the same proof gate: static scan, the in-file `#print axioms` audit of every public theorem, the Wave 6
# headline-obligation manifest in run_verify.aln, then `lean -DwarningAsError=true`. FAILS, exit 1, if lean is missing.
verify-wave6: build/alien-compiler build/alien build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	[ -f bench/verify/web/AlienWebWave6Safety.lean ] || { echo "ERROR: missing bench/verify/web/AlienWebWave6Safety.lean" >&2; exit 1; }; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/web/AlienWebWave6Safety.lean

# Verify the four Init-only AlienWeb + AlienMVC Wave 7 safety models (W7-M1..W7-M4, docs/designs/web/alien-web-wave7-design.md
# §7) with the same proof gate plus whole-prefix SHA-256 pinning (AlienWebWave7Safety.pins), exact regenerated vector
# bytes against tests/web/w7_vectors.sexp, the Wave 7 headline-obligation manifest, synthetic `#print axioms` audit of
# every public theorem (including every `vec_<n>`), and `lean -DwarningAsError=true`. FAILS, exit 1, if lean is missing.
verify-wave7: build/alien-compiler build/alien build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	[ -f bench/verify/web/AlienWebWave7Safety.lean ] || { echo "ERROR: missing bench/verify/web/AlienWebWave7Safety.lean" >&2; exit 1; }; \
	[ -f bench/verify/web/AlienWebWave7Safety.pins ] || { echo "ERROR: missing bench/verify/web/AlienWebWave7Safety.pins" >&2; exit 1; }; \
	[ -f tests/web/w7_vectors.sexp ] || { echo "ERROR: missing tests/web/w7_vectors.sexp" >&2; exit 1; }; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/web/AlienWebWave7Safety.lean

# Verify the three Init-only AlienWeb + AlienMVC Wave 7.5 safety models (W75-M1..W75-M3: HEAD framing,
# single byte-range / If-Range / bounded pread slicing, and 103 Early Hints injection freedom & suppression)
# with static scan, required headline-theorem manifest, explicit `#print axioms` audit of every public theorem,
# and `lean -DwarningAsError=true`. FAILS, exit 1, if lean is missing.
verify-wave75: build/alien-compiler build/alien build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	[ -f bench/verify/web/AlienWebWave75Safety.lean ] || { echo "ERROR: missing bench/verify/web/AlienWebWave75Safety.lean" >&2; exit 1; }; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/web/AlienWebWave75Safety.lean

# Verify the five Init-only AlienWeb + AlienMVC Wave 8 safety models (W8-M1..W8-M5, docs/designs/web/alien-web-wave8-design.md
# §8) with whole-prefix SHA-256 pinning (AlienWebWave8Safety.pins), exact regenerated vector bytes against
# tests/web/w8_vectors.sexp, the Wave 8 headline/witness manifest, explicit `#print axioms` audit of every
# public theorem (including every `vec_<n>`), and `lean -DwarningAsError=true`. FAILS, exit 1, if lean is missing.
verify-wave8: build/alien-compiler build/alien build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	[ -f bench/verify/web/AlienWebWave8Safety.lean ] || { echo "ERROR: missing bench/verify/web/AlienWebWave8Safety.lean" >&2; exit 1; }; \
	[ -f bench/verify/web/AlienWebWave8Safety.pins ] || { echo "ERROR: missing bench/verify/web/AlienWebWave8Safety.pins" >&2; exit 1; }; \
	[ -f tests/web/w8_vectors.sexp ] || { echo "ERROR: missing tests/web/w8_vectors.sexp" >&2; exit 1; }; \
	./bench/verify/run_verify.aln --gen-w8-vectors --check; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/web/AlienWebWave8Safety.lean

# Verify AlienWeb core protocol safety proofs (bench/verify/web/AlienWebSafety.lean) and the header value guard proved over
# lib/web/types.aln (WebHeaderGuardProofs.lean) with a fresh extraction and its production mutant gate.
verify-web-core: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	[ -f bench/verify/web/AlienWebSafety.lean ] || { echo "ERROR: missing bench/verify/web/AlienWebSafety.lean" >&2; exit 1; }; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/web/AlienWebSafety.lean; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/web/WebHeaderGuardProofs.lean; \
	./bench/verify/app_bind/check-app-bind-extraction.aln --suite web-header --check; \
	./bench/verify/app_bind/check-app-bind-extraction.aln --suite web-header --mutants --jobs "$(VERIFY_JOBS)"

# Zstandard RFC 8878 Lean 4.36.0 files (2 mechanical alien-lean extractions + 2 proof modules; referenced by verify-zstd and check-test-hygiene).
ZSTD_LEAN_FILES := bench/verify/zstd/ZstdFseExtracted.lean bench/verify/zstd/ZstdFrameExtracted.lean \
	bench/verify/zstd/ZstdFseHuffProof.lean bench/verify/zstd/ZstdSeqFrameProof.lean

# Verify RFC 8878 Zstandard extracted Lean 4.36.0 proofs (zero-drift 31-root alien-lean extraction + frozen statement contracts + axiom-audited theorems + 10 real-production mutants).
verify-zstd: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-zstd requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(ZSTD_LEAN_FILES) bench/verify/zstd/zstd_roots.txt bench/verify/zstd/ZstdFseHuffContract.txt bench/verify/zstd/ZstdSeqFrameContract.txt; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite zstd; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/zstd/ZstdFseHuffProof.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/zstd/ZstdSeqFrameProof.lean; \
	./bench/verify/zstd/test-zstd-mutants.aln --lean "$$LEAN_BIN"

# Checked codec emitter Lean 4.36.0 files (22-root mechanical alien-lean extraction + wire-level LZ4 & Zstd proofs; referenced by verify-codec).
CODEC_LEAN_FILES := bench/verify/codec/CodecEmitExtracted.lean bench/verify/codec/CodecEmitProof.lean

# Verify checked codec emitter Lean 4.36.0 proofs (zero-drift 22-root extraction + wire-level LZ4 & Zstd theorems + 1,024 fuzz cases + O(N) zero-copy GC check + 14 semantic mutants).
verify-codec: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-codec requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(CODEC_LEAN_FILES) bench/verify/codec/codec_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/codec/test-codec-mutants.aln; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite codec; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/codec/CodecEmitExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/codec/CodecEmitProof.lean; \
	./bench/verify/codec/test-codec-mutants.aln --lean "$$LEAN_BIN"

# Correctly-rounded binary32 math Lean 4.36.0 files (12-root mechanical alien-lean extraction + 3-binade Ziv proofs; referenced by verify-f32-math).
F32_MATH_LEAN_FILES := bench/verify/f32_math/F32MathExtracted.lean bench/verify/f32_math/F32MathProof.lean

# Verify lib/f32_math Lean 4.36.0 proofs (zero-drift 12-root extraction + 3-binade Ziv rounding theorems + 19 real-production mutants).
verify-f32-math: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-f32-math requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(F32_MATH_LEAN_FILES) bench/verify/f32_math/f32_math_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/f32_math/test-f32-math-mutants.aln; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite f32-math; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/f32_math/F32MathExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/f32_math/F32MathProof.lean; \
	./bench/verify/f32_math/test-f32-math-mutants.aln --lean "$$LEAN_BIN"

# Run just the registered mutation gate, without the verify-* freshness and axiom checks.
MUTANT_JOBS ?= 4
MUTANT_SUITES := asn1 bmp bzip2 cbor cose dns elf flac gif gzip http1 http2 jpeg jwt lz4 macho \
	msgpack multipart pe pem png proto quic snappy sqlite ssh swiss tar tls13 ttf uri wav webp \
	wire ws x509 xz zip zstd
MUTANT_SUITE_TARGETS := $(addprefix test-,$(addsuffix -mutants,$(MUTANT_SUITES)))
.PHONY: $(MUTANT_SUITE_TARGETS)
$(MUTANT_SUITE_TARGETS): test-%-mutants: build/alien-compiler build/alien build/alien-lean build/alien-run bench/verify/refute/RefuteKit.lean.in
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./bench/verify/run-mutants.aln --suite "$(patsubst test-%-mutants,%,$@)" --jobs "$(MUTANT_JOBS)"

# 16-byte SIMD SwissTable map Lean 4.36.0 files (29-root mechanical alien-lean extraction + SIMD16-mask/probe/rehash proofs; referenced by verify-swiss-map).
SWISS_MAP_LEAN_FILES := bench/verify/swiss_map/SwissMapExtracted.lean bench/verify/swiss_map/SwissMapProof.lean

# Verify lib/swiss_map Lean 4.36.0 proofs (zero-drift 29-root extraction + bijective hash/sentinel/SIMD16-mask/triangular-probe/rehash theorems + 28 real-production mutants).
verify-swiss-map: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-swiss-map requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(SWISS_MAP_LEAN_FILES) bench/verify/swiss_map/swiss_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/swiss_map/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite swiss-map; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/swiss_map/SwissMapExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/swiss_map/SwissMapProof.lean; \
	./bench/verify/run-mutants.aln --suite swiss --lean "$$LEAN_BIN"

# Checked Wasm32 & HPACK/HTTP/2 wire codec Lean 4.36.0 files (55-root mechanical alien-lean extraction + wire proofs; referenced by verify-wire-checked).
WIRE_CHECKED_LEAN_FILES := bench/verify/wire_checked/WireCheckedExtracted.lean bench/verify/wire_checked/WireCheckedProof.lean

# Verify lib/wasm_checked and lib/hpack_checked Lean 4.36.0 proofs (zero-drift 55-root extraction + Wasm LEB128/header/UTF-8/section/emitter & HPACK/HTTP/2 frame/padding/SETTINGS/dyn-table theorems + 49 real-production mutants).
WIRE_MUTANT_JOBS ?= 8
verify-wire-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-wire-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(WIRE_CHECKED_LEAN_FILES) bench/verify/wire_checked/wire_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/wire_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite wire-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/wire_checked/WireCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/wire_checked/WireCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite wire --lean "$$LEAN_BIN" --jobs $(WIRE_MUTANT_JOBS)

# Checked RFC 1035 / EDNS0 DNS wire codec Lean 4.36.0 files (57-root mechanical alien-lean extraction + proofs; referenced by verify-dns-checked).
DNS_CHECKED_LEAN_FILES := bench/verify/dns_checked/DnsCheckedExtracted.lean bench/verify/dns_checked/DnsCheckedProof.lean

# Verify lib/dns_checked Lean 4.36.0 proofs (zero-drift 57-root extraction + header/name/cycle/tag/RR/EDNS0/NSEC/SVCB-HTTPS/message theorems + 51 real-production mutants).
verify-dns-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-dns-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(DNS_CHECKED_LEAN_FILES) bench/verify/dns_checked/dns_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/dns_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite dns-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/dns_checked/DnsCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/dns_checked/DnsCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite dns --lean "$$LEAN_BIN" --jobs 8

# Checked RFC 6455 WebSocket wire codec Lean 4.36.0 files (27-root mechanical alien-lean extraction + proofs; referenced by verify-ws-checked).
WS_CHECKED_LEAN_FILES := bench/verify/ws_checked/WsCheckedExtracted.lean bench/verify/ws_checked/WsCheckedProof.lean

# Verify lib/ws_checked Lean 4.36.0 proofs (zero-drift 27-root extraction + frame header/canonicality/MSB=0/control/close-code/RFC 3629 UTF-8/XOR involution theorems + 39 real-production mutants).
verify-ws-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-ws-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(WS_CHECKED_LEAN_FILES) bench/verify/ws_checked/ws_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/ws_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite ws-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/ws_checked/WsCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/ws_checked/WsCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite ws --lean "$$LEAN_BIN" --jobs 8

# Checked X.690 ASN.1 DER wire codec Lean 4.36.0 files (66-root mechanical alien-lean extraction + proofs; referenced by verify-asn1-checked).
ASN1_CHECKED_LEAN_FILES := bench/verify/asn1_checked/Asn1CheckedExtracted.lean bench/verify/asn1_checked/Asn1CheckedProof.lean
ASN1_MUTANT_JOBS ?= 12

# Verify lib/asn1_checked Lean 4.36.0 proofs (zero-drift 66-root extraction + tag/length/primitive/time/container/SET/DerValidTree/encoder theorems + 61 real-production mutants).
verify-asn1-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-asn1-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(ASN1_CHECKED_LEAN_FILES) bench/verify/asn1_checked/asn1_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/asn1_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite asn1-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/asn1_checked/Asn1CheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/asn1_checked/Asn1CheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite asn1 --lean "$$LEAN_BIN" --jobs $(ASN1_MUTANT_JOBS)

# Checked RFC 9000 / RFC 9369 / RFC 8999 QUIC wire codec Lean 4.36.0 files (55-root mechanical alien-lean extraction + proofs; referenced by verify-quic-checked).
QUIC_CHECKED_LEAN_FILES := bench/verify/quic_checked/QuicCheckedExtracted.lean bench/verify/quic_checked/QuicCheckedProof.lean
QUIC_MUTANT_JOBS ?= 12

# Verify lib/quic_checked Lean 4.36.0 proofs (zero-drift 55-root extraction + 62-bit varint/RFC 8999+9000+9369 header/Retry/ACK/CRYPTO/STREAM/MAX_STREAMS/NEW_CID/UTF-8/QuicValidFrameStream/encoder theorems + 55 real-production mutants).
verify-quic-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-quic-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(QUIC_CHECKED_LEAN_FILES) bench/verify/quic_checked/quic_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/quic_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite quic-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/quic_checked/QuicCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/quic_checked/QuicCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite quic --lean "$$LEAN_BIN" --jobs $(QUIC_MUTANT_JOBS)

# Checked RFC 8446 TLS 1.3 wire codec Lean 4.36.0 files (73-root mechanical alien-lean extraction + proofs; referenced by verify-tls13-checked).
TLS13_CHECKED_LEAN_FILES := bench/verify/tls13_checked/Tls13CheckedExtracted.lean bench/verify/tls13_checked/Tls13CheckedProof.lean
TLS13_MUTANT_JOBS ?= 12

# Verify lib/tls13_checked Lean 4.36.0 proofs (zero-drift 73-root extraction + record/stream/RFC 8446 Table 1 & PSK/dual 65580-bit bitset/handshake/exact error-code/encoder theorems + 123 real-production mutants).
verify-tls13-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-tls13-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(TLS13_CHECKED_LEAN_FILES) bench/verify/tls13_checked/tls13_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/tls13_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite tls13-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/tls13_checked/Tls13CheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/tls13_checked/Tls13CheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite tls13 --lean "$$LEAN_BIN" --jobs $(TLS13_MUTANT_JOBS)

# Checked RFC 9113 HTTP/2 wire codec Lean 4.36.0 files (33-root mechanical alien-lean extraction + proofs; referenced by verify-http2-checked).
HTTP2_CHECKED_LEAN_FILES := bench/verify/http2_checked/Http2CheckedExtracted.lean bench/verify/http2_checked/Http2CheckedProof.lean
HTTP2_MUTANT_JOBS ?= 12

# Verify lib/http2_checked Lean 4.36.0 proofs (zero-drift 33-root extraction + preface/SETTINGS/all 10 frame types/all 48 negative error-return sites plus exact frame/stream payload-error propagation/CONTINUATION lockout/stream/6 canonical encoders + 101 real-production mutants).
verify-http2-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-http2-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(HTTP2_CHECKED_LEAN_FILES) bench/verify/http2_checked/http2_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/http2_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite http2-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/http2_checked/Http2CheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/http2_checked/Http2CheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite http2 --lean "$$LEAN_BIN" --jobs $(HTTP2_MUTANT_JOBS)

# Checked RFC 8949 CBOR wire codec Lean 4.36.0 files (108-root mechanical alien-lean extraction + CBOR proofs; referenced by verify-cbor-checked).
CBOR_CHECKED_LEAN_FILES := bench/verify/cbor_checked/CborCheckedExtracted.lean bench/verify/cbor_checked/CborCheckedProof.lean

# Verify lib/cbor_checked Lean 4.36.0 proofs (zero-drift 108-root extraction + RFC 8949 canonical AI/simple/float/UTF-8/key-order/signed-zero/head-roundtrip/validator theorems + 42 real-production mutants).
CBOR_MUTANT_JOBS ?= 8
verify-cbor-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-cbor-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(CBOR_CHECKED_LEAN_FILES) bench/verify/cbor_checked/cbor_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/cbor_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite cbor-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/cbor_checked/CborCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/cbor_checked/CborCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite cbor --lean "$$LEAN_BIN" --jobs $(CBOR_MUTANT_JOBS)

# Checked Protobuf v2/v3 wire codec Lean 4.36.0 files (44-root mechanical alien-lean extraction + Protobuf proofs; referenced by verify-proto-checked).
PROTO_CHECKED_LEAN_FILES := bench/verify/proto_checked/ProtoCheckedExtracted.lean bench/verify/proto_checked/ProtoCheckedProof.lean

# Verify lib/proto_checked Lean 4.36.0 proofs (zero-drift 44-root extraction + varint/tag/checked-ZigZag64/packed/group/message theorems + 33 real-production mutants).
PROTO_MUTANT_JOBS ?= 8
verify-proto-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-proto-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(PROTO_CHECKED_LEAN_FILES) bench/verify/proto_checked/proto_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/proto_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite proto-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/proto_checked/ProtoCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/proto_checked/ProtoCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite proto --lean "$$LEAN_BIN" --jobs $(PROTO_MUTANT_JOBS)

# Checked MessagePack wire codec Lean 4.36.0 files (68-root mechanical alien-lean extraction + MessagePack proofs; referenced by verify-msgpack-checked).
MSGPACK_CHECKED_LEAN_FILES := bench/verify/msgpack_checked/MsgpackCheckedExtracted.lean bench/verify/msgpack_checked/MsgpackCheckedProof.lean

# Verify lib/msgpack_checked Lean 4.36.0 proofs (zero-drift 68-root extraction + 256-byte format partition/canonical/UTF-8/NaN/validator/encoder theorems + 77 real-production mutants).
MSGPACK_MUTANT_JOBS ?= 8
verify-msgpack-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-msgpack-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(MSGPACK_CHECKED_LEAN_FILES) bench/verify/msgpack_checked/msgpack_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/msgpack_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite msgpack-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/msgpack_checked/MsgpackCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/msgpack_checked/MsgpackCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite msgpack --lean "$$LEAN_BIN" --jobs $(MSGPACK_MUTANT_JOBS)

# Checked JWS/JWT & Base64URL auth codec Lean 4.36.0 files (65-root mechanical alien-lean extraction + JWT/Base64URL proofs; referenced by verify-jwt-checked).
JWT_CHECKED_LEAN_FILES := bench/verify/jwt_checked/JwtCheckedExtracted.lean bench/verify/jwt_checked/JwtCheckedProof.lean

# Verify lib/jwt_checked Lean 4.36.0 proofs (zero-drift 65-root extraction + Base64URL non-malleability/alg:none impossibility/RFC 8259/RFC 7515/roundtrip theorems + 81 real-production mutants).
JWT_MUTANT_JOBS ?= 8
verify-jwt-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-jwt-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(JWT_CHECKED_LEAN_FILES) bench/verify/jwt_checked/jwt_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/jwt_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite jwt-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/jwt_checked/JwtCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/jwt_checked/JwtCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite jwt --lean "$$LEAN_BIN" --jobs $(JWT_MUTANT_JOBS)

# Checked RFC 9110/9112 HTTP/1.1 wire & anti-smuggling codec Lean 4.36.0 files (118-root mechanical alien-lean extraction + HTTP/1.1 proofs; referenced by verify-http1-checked).
HTTP1_CHECKED_LEAN_FILES := bench/verify/http1_checked/Http1CheckedExtracted.lean bench/verify/http1_checked/Http1CheckedProof.lean

# Verify lib/http1_checked Lean 4.36.0 proofs (zero-drift 118-root extraction + universal
# anti-smuggling/Host-guard/RFC-9112-304/61-bit theorems + concrete RFC 3986
# IPv6/Host/roundtrip witnesses + 111 real-production mutants).
HTTP1_MUTANT_JOBS ?= 16
verify-http1-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-http1-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(HTTP1_CHECKED_LEAN_FILES) bench/verify/http1_checked/http1_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/http1_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite http1-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/http1_checked/Http1CheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/http1_checked/Http1CheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite http1 --lean "$$LEAN_BIN" --jobs $(HTTP1_MUTANT_JOBS)

# Checked RFC 3986 URI/URL & anti-SSRF codec Lean 4.36.0 files (85-root mechanical alien-lean extraction + URI/URL proofs; referenced by verify-uri-checked).
URI_CHECKED_LEAN_FILES := bench/verify/uri_checked/UriCheckedExtracted.lean bench/verify/uri_checked/UriCheckedProof.lean

# Verify lib/uri_checked Lean 4.36.0 proofs (zero-drift 85-root extraction + universal dangerous-scheme/mandatory-authority/all-scheme-pct-host/SSRF/path-traversal/61-bit theorems + concrete witnesses + 88 real-production mutants).
URI_MUTANT_JOBS ?= 16
verify-uri-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-uri-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(URI_CHECKED_LEAN_FILES) bench/verify/uri_checked/uri_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/uri_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite uri-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/uri_checked/UriCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/uri_checked/UriCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite uri --lean "$$LEAN_BIN" --jobs $(URI_MUTANT_JOBS)

# Checked RFC 7468 PEM armor & non-malleable RFC 4648 Base64 codec Lean 4.36.0 files (93-root mechanical alien-lean extraction + PEM proofs; referenced by verify-pem-checked).
PEM_CHECKED_LEAN_FILES := bench/verify/pem_checked/PemCheckedExtracted.lean bench/verify/pem_checked/PemCheckedProof.lean

# Verify lib/pem_checked Lean 4.36.0 proofs (zero-drift 93-root extraction + universal Base64 bijection/non-malleable trailing-bit/label-match/allowlist/flags/reused-meta/61-bit/cap-monotonicity/error-unchanged theorems + concrete witnesses + 90 real-production mutants).
PEM_MUTANT_JOBS ?= 16
verify-pem-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-pem-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(PEM_CHECKED_LEAN_FILES) bench/verify/pem_checked/pem_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/pem_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite pem-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/pem_checked/PemCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/pem_checked/PemCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite pem --lean "$$LEAN_BIN" --jobs $(PEM_MUTANT_JOBS)

# Checked RFC 5280 X.509 v3 DER certificate anti-CVE codec Lean 4.36.0 files (125-root mechanical alien-lean extraction + X.509 proofs; referenced by verify-x509-checked).
X509_CHECKED_LEAN_FILES := bench/verify/x509_checked/X509CheckedExtracted.lean bench/verify/x509_checked/X509CheckedProof.lean

# Verify lib/x509_checked Lean 4.36.0 proofs (zero-drift 125-root extraction + universal DER non-malleability/no-constructed-primitives/reserved-0x0F/schema-less-DER-primitives-T61-diacritic-BMP-Universal-ENUMERATED-REL-OID-Numeric/alg-substitution/strict-Name-RDN-SET-order-UTF8/version-gating/serial-20B/validity-calendar/canonical-KeyUsage-bits-0..8/pathLen-keyCertSign/4-validated-critical-exts/deep-DER-SAN-CVE-2009-2408/61-bit theorems + concrete witnesses + 105 real-production mutants).
X509_MUTANT_JOBS ?= 16
verify-x509-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-x509-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(X509_CHECKED_LEAN_FILES) bench/verify/x509_checked/x509_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/x509_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite x509-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/x509_checked/X509CheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/x509_checked/X509CheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite x509 --lean "$$LEAN_BIN" --jobs $(X509_MUTANT_JOBS)

# Checked RFC 9052 / RFC 9053 / RFC 8392 COSE_Sign1, COSE_Mac0 & CWT Claims anti-CVE codec Lean 4.36.0 files (107-root mechanical alien-lean extraction + COSE proofs; referenced by verify-cose-checked).
COSE_CHECKED_LEAN_FILES := bench/verify/cose_checked/CoseCheckedExtracted.lean bench/verify/cose_checked/CoseCheckedProof.lean

# Verify lib/cose_checked Lean 4.36.0 proofs (zero-drift 107-root extraction + universal flags/alg-mask/meta-hygiene/fix61/Sign1-vs-Mac0 alg-confusion/unprot-alg-crit-forbid/float16-NaN/16MiB-cap/encoder-error-untouched theorems + concrete witnesses + 89/89 real-production mutants).
COSE_MUTANT_JOBS ?= 16
verify-cose-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-cose-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(COSE_CHECKED_LEAN_FILES) bench/verify/cose_checked/cose_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/cose_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite cose-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/cose_checked/CoseCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/cose_checked/CoseCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite cose --lean "$$LEAN_BIN" --jobs $(COSE_MUTANT_JOBS)

# Checked RFC 7578 / RFC 2046 multipart/form-data anti-CVE codec Lean 4.36.0 files (110-root mechanical alien-lean extraction + multipart proofs; referenced by verify-multipart-checked).
MULTIPART_CHECKED_LEAN_FILES := bench/verify/multipart_checked/MultipartCheckedExtracted.lean bench/verify/multipart_checked/MultipartCheckedProof.lean

# Verify lib/multipart_checked Lean 4.36.0 proofs (zero-drift 110-root extraction + universal flags/RFC-2046-bchar/boundary-bounds/meta-hygiene/stale-table-clearing/filename-traversal/RFC-5987-ext-param/CTE-smuggling/obs-fold/strict-CRLF/64B-delim-LWS/bounded-body-scan/O(1)-encoder-dst-cap/encoder-error-untouched theorems + concrete witnesses + 96/96 real-production mutants).
MULTIPART_MUTANT_JOBS ?= 16
verify-multipart-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-multipart-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(MULTIPART_CHECKED_LEAN_FILES) bench/verify/multipart_checked/multipart_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/multipart_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite multipart-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/multipart_checked/MultipartCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/multipart_checked/MultipartCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite multipart --lean "$$LEAN_BIN" --jobs $(MULTIPART_MUTANT_JOBS)

# Checked RFC 4251/4253/4252/5656/8332/8709 SSHv2 anti-CVE codec Lean 4.36.0 files (103-root mechanical alien-lean extraction + SSHv2 proofs; referenced by verify-ssh-checked).
SSH_CHECKED_LEAN_FILES := bench/verify/ssh_checked/SshCheckedExtracted.lean bench/verify/ssh_checked/SshCheckedProof.lean

# Verify lib/ssh_checked Lean 4.36.0 proofs (zero-drift 103-root extraction + universal banner/packet/ETM-AEAD/Terrapin strict-KEX/KEXINIT none-downgrade/pubkey/sig/canonical-mpint/61-bit/error-unchanged theorems + concrete witnesses + 109/109 real-production mutants).
SSH_MUTANT_JOBS ?= 16
verify-ssh-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-ssh-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(SSH_CHECKED_LEAN_FILES) bench/verify/ssh_checked/ssh_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/ssh_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite ssh-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/ssh_checked/SshCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/ssh_checked/SshCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite ssh --lean "$$LEAN_BIN" --jobs $(SSH_MUTANT_JOBS)

# Checked System V gABI ELF64 anti-CVE loader codec Lean 4.36.0 files (82-root mechanical alien-lean extraction + ELF64 and kernel-image profile proofs; referenced by verify-elf-checked).
ELF_CHECKED_LEAN_FILES := bench/verify/elf_checked/ElfCheckedExtracted.lean bench/verify/elf_checked/ElfCheckedProof.lean

# Verify lib/elf_checked Lean 4.36.0 proofs (zero-drift 82-root extraction + universal u64 fixnum-61 safety/pow2/flags/W^X PT_LOAD & page-W^X & GNU_STACK & GNU_RELRO/pairwise-disjoint ascending PT_LOAD/PT_INTERP/PT_TLS/SHT/error-unchanged encoders theorems + 32-bit (hi, lo) limb kernel-image profile soundness (canonical high-half VA, no-wrap page spans, low PA, gABI p_offset/p_align and p_paddr/p_vaddr page-offset congruence, W^X, VA/PA page disjointness, file-backed PF_R|PF_X entry, 61-bit limb intermediates, boxed AVal root correspondence) + concrete witnesses + 45-image runtime kernel corpus + 196/196 real-production mutants).
ELF_MUTANT_JOBS ?= 16
verify-elf-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-elf-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(ELF_CHECKED_LEAN_FILES) bench/verify/elf_checked/elf_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/elf_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite elf-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/elf_checked/ElfCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/elf_checked/ElfCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite elf --lean "$$LEAN_BIN" --jobs $(ELF_MUTANT_JOBS)

# Checked RFC 2083 PNG anti-CVE header/chunk codec Lean 4.36.0 files (53-root mechanical alien-lean extraction + PNG proofs; referenced by verify-png-checked).
PNG_CHECKED_LEAN_FILES := bench/verify/png_checked/PngCheckedExtracted.lean bench/verify/png_checked/PngCheckedProof.lean

# Verify lib/png_checked Lean 4.36.0 proofs (zero-drift 53-root typed extraction, 0 AValModel + 19 universal theorems incl. exact 7-pass Adam7 spec + 1 concrete end-to-end 1x1 RGBA8 encoder->validator witness + 103 real-production mutants + 500,000 fuzz).
PNG_MUTANT_JOBS ?= 16
verify-png-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-png-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(PNG_CHECKED_LEAN_FILES) bench/verify/png_checked/png_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/png_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite png-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/png_checked/PngCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/png_checked/PngCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite png --lean "$$LEAN_BIN" --jobs $(PNG_MUTANT_JOBS) --fuzz-iters 500000

# Checked POSIX ustar + PAX Tar anti-CVE codec Lean 4.36.0 files (94-root mechanical alien-lean extraction + Tar proofs; referenced by verify-tar-checked).
TAR_CHECKED_LEAN_FILES := bench/verify/tar_checked/TarCheckedExtracted.lean bench/verify/tar_checked/TarCheckedProof.lean

# Verify lib/tar_checked Lean 4.36.0 proofs (zero-drift 94-root extraction + universal Windows-device-name/Tar-Slip CVE-2007-4559/symlink-escape/checksum/octal-base256/PAX-anti-smuggling-size-desync/index-reuse/invalid-cap-clear/flags/61-bit/encoder-untouched theorems + concrete witnesses + 159 real-production mutants + 500K fuzz).
TAR_MUTANT_JOBS ?= 16
verify-tar-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-tar-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(TAR_CHECKED_LEAN_FILES) bench/verify/tar_checked/tar_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/tar_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite tar-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/tar_checked/TarCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/tar_checked/TarCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite tar --lean "$$LEAN_BIN" --jobs $(TAR_MUTANT_JOBS)

# Checked PKZIP / ZIP64 / Zip-Slip / Janus / Zip-Bomb anti-CVE codec Lean 4.36.0 files (85-root mechanical alien-lean extraction + Zip proofs; referenced by verify-zip-checked).
ZIP_CHECKED_LEAN_FILES := bench/verify/zip_checked/ZipCheckedExtracted.lean bench/verify/zip_checked/ZipCheckedProof.lean

# Verify lib/zip_checked Lean 4.36.0 proofs (zero-drift 85-root extraction + universal Windows-device-name/Zip-Slip CVE-2018-1002200/Janus CVE-2017-13156/ZIP64/extra-TLV-EOCD-tail-sig/overlapping-LFH/ratio-cap-zip-bomb/CRC32/flags/reused-meta/61-bit/encoder-untouched theorems + concrete witnesses + 161 real-production mutants + 500K fuzz).
ZIP_MUTANT_JOBS ?= 16
verify-zip-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-zip-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(ZIP_CHECKED_LEAN_FILES) bench/verify/zip_checked/zip_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/zip_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite zip-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/zip_checked/ZipCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/zip_checked/ZipCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite zip --lean "$$LEAN_BIN" --jobs $(ZIP_MUTANT_JOBS)

# Checked RFC 1952 Gzip + RFC 1950 Zlib anti-CVE codec Lean 4.36.0 files (59-root mechanical alien-lean extraction + Gzip/Zlib proofs; referenced by verify-gzip-checked).
GZIP_CHECKED_LEAN_FILES := bench/verify/gzip_checked/GzipCheckedExtracted.lean bench/verify/gzip_checked/GzipCheckedProof.lean

# Verify lib/gzip_checked Lean 4.36.0 proofs (zero-drift 59-root extraction, 0 AValModel in Proof + 20 universal theorems + 11 extracted *_spec + 4 concrete witnesses + 104 pairwise-distinct real-production mutants + 500,000 fuzz).
GZIP_MUTANT_JOBS ?= 16
verify-gzip-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-gzip-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(GZIP_CHECKED_LEAN_FILES) bench/verify/gzip_checked/gzip_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/gzip_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite gzip-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/gzip_checked/GzipCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/gzip_checked/GzipCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite gzip --lean "$$LEAN_BIN" --jobs $(GZIP_MUTANT_JOBS) --fuzz-iters 500000

# Checked Windows/OS2 BMP + RLE4/RLE8 anti-CVE codec Lean 4.36.0 files (50-root mechanical alien-lean extraction + BMP proofs; referenced by verify-bmp-checked).
BMP_CHECKED_LEAN_FILES := bench/verify/bmp_checked/BmpCheckedExtracted.lean bench/verify/bmp_checked/BmpCheckedProof.lean

# Verify lib/bmp_checked Lean 4.36.0 proofs (zero-drift 50-root extraction, 0 AValModel in proof + 18 universal theorems + 6 extracted *_spec + 4 concrete witnesses + 100 real-production mutants + 500,000 fuzz).
BMP_MUTANT_JOBS ?= 16
verify-bmp-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-bmp-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(BMP_CHECKED_LEAN_FILES) bench/verify/bmp_checked/bmp_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/bmp_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite bmp-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/bmp_checked/BmpCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/bmp_checked/BmpCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite bmp --lean "$$LEAN_BIN" --jobs $(BMP_MUTANT_JOBS) --fuzz-iters 500000

# Checked XZ File Format v1.0.4 anti-CVE codec Lean 4.36.0 files (61-root mechanical alien-lean extraction + XZ proofs; referenced by verify-xz-checked).
XZ_CHECKED_LEAN_FILES := bench/verify/xz_checked/XzCheckedExtracted.lean bench/verify/xz_checked/XzCheckedProof.lean

# Verify lib/xz_checked Lean 4.36.0 proofs (zero-drift 61-root extraction, 0 AValModel in proof + 19 universal theorems + 15 extracted *_spec + 4 concrete witnesses + 100 real-production mutants + 500,000 fuzz).
XZ_MUTANT_JOBS ?= 16
verify-xz-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-xz-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(XZ_CHECKED_LEAN_FILES) bench/verify/xz_checked/xz_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/xz_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite xz-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/xz_checked/XzCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/xz_checked/XzCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite xz --lean "$$LEAN_BIN" --jobs $(XZ_MUTANT_JOBS) --fuzz-iters 500000

# Checked XAOA 124-byte / 28-section wire validator Lean 4.36.0 proof (30-root mechanical alien-lean extraction + proofs; referenced by verify-xaoa-checked).
XAOA_CHECKED_LEAN_FILES := bench/verify/xaoa_checked_proof.lean

# Verify tools/xao_linker/xa_xao_checked.aln Lean 4.36.0 proofs (zero-drift 30-root extraction + header/slot11-12/fspan/dspan/xis_use partition, exec-target, preserved-slot & strict half-open theorems, 0 sorry, 100% axiom audited).
verify-xaoa-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-xaoa-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in bench/verify/xaoa_checked_proof.lean tools/xao_linker/xa_xao_checked.aln bench/verify/check-xaoa-extraction.aln; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-xaoa-extraction.aln --check; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/xaoa_checked_proof.lean; \
	./bench/verify/run_verify.aln --provenance-check bench/verify/xaoa_checked_proof.lean; \
	LEAN_BIN="$$LEAN_BIN" ./bench/verify/check-xaoa-extraction.aln --check-mutants

# Checked GIF87a/GIF89a anti-CVE codec Lean 4.36.0 files (45-root mechanical alien-lean extraction + GIF proofs; referenced by verify-gif-checked).
GIF_CHECKED_LEAN_FILES := bench/verify/gif_checked/GifCheckedExtracted.lean bench/verify/gif_checked/GifCheckedProof.lean

# Verify lib/gif_checked Lean 4.36.0 proofs (zero-drift 45-root extraction + universal GIF87a/GIF89a LSD/CVE-2021-40633/GCT/LCT/LZW/extension/subblock-storm/decompression-bomb/flags/meta-hygiene/encoder-untouched theorems + concrete witnesses + 100 real-production mutants + 500K fuzz).
GIF_MUTANT_JOBS ?= 16
verify-gif-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-gif-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(GIF_CHECKED_LEAN_FILES) bench/verify/gif_checked/gif_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/gif_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite gif-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/gif_checked/GifCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/gif_checked/GifCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite gif --lean "$$LEAN_BIN" --jobs $(GIF_MUTANT_JOBS) --fuzz-iters 500000

# Checked RIFF/WAVE PCM, IEEE-Float & WAVE_FORMAT_EXTENSIBLE audio codec Lean 4.36.0 files (41-root mechanical alien-lean extraction + WAV proofs; referenced by verify-wav-checked).
WAV_CHECKED_LEAN_FILES := bench/verify/wav_checked/WavCheckedExtracted.lean bench/verify/wav_checked/WavCheckedProof.lean

# Verify lib/wav_checked Lean 4.36.0 proofs (zero-drift 41-root extraction + universal flags/meta-hygiene/RIFF-WAVE/chunk-framing/chunk-storm/fmt-data-order/bits-GUID/PCM-float-extensible/arithmetic-consistency/data-alignment-bomb/unknown-aux/error-hygiene/wav-valid/encoder-untouched theorems + 4 concrete witnesses + 100 real-production mutants + 500K fuzz).
WAV_MUTANT_JOBS ?= 16
verify-wav-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-wav-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(WAV_CHECKED_LEAN_FILES) bench/verify/wav_checked/wav_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/wav_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite wav-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/wav_checked/WavCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/wav_checked/WavCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite wav --lean "$$LEAN_BIN" --jobs $(WAV_MUTANT_JOBS) --fuzz-iters 500000

# Checked RFC 9649 WebP RIFF/VP8/VP8L/VP8X/ANIM/ANMF/ALPH codec Lean 4.36.0 files (39-root mechanical alien-lean extraction + WebP proofs; referenced by verify-webp-checked).
WEBP_CHECKED_LEAN_FILES := bench/verify/webp_checked/WebpCheckedExtracted.lean bench/verify/webp_checked/WebpCheckedProof.lean

# Verify lib/webp_checked Lean 4.36.0 proofs (zero-drift 39-root extraction + universal flags/meta-hygiene/RIFF-WEBP/chunk-framing/chunk-storm/VP8/VP8L/simple-container/VP8X/policy/chunk-order/ANIM-ALPH/ANMF/bomb-caps/error-hygiene/webp-valid/encoder-untouched theorems + 4 concrete witnesses + 100 real-production mutants + 500K fuzz).
WEBP_MUTANT_JOBS ?= 16
verify-webp-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-webp-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(WEBP_CHECKED_LEAN_FILES) bench/verify/webp_checked/webp_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/webp_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite webp-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/webp_checked/WebpCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/webp_checked/WebpCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite webp --lean "$$LEAN_BIN" --jobs $(WEBP_MUTANT_JOBS) --fuzz-iters 500000

# Checked RFC 8878 Zstandard frame header, window-bomb guard, skippable frames & block-chain codec Lean 4.36.0 files (46-root mechanical alien-lean extraction + Zstd proofs; referenced by verify-zstd-checked).
ZSTD_CHECKED_LEAN_FILES := bench/verify/zstd_checked/ZstdCheckedExtracted.lean bench/verify/zstd_checked/ZstdCheckedProof.lean

# Verify lib/zstd_checked Lean 4.36.0 proofs (zero-drift 46-root extraction + universal flags/meta-hygiene/magic-skippable/FHD/window-size-bomb/FCS-overflow-cap/header-metadata/block-chain-truncation-max-blocks/finish-frame-checksum-trailing/skippable-policy/error-hygiene/zstd-valid/encoder-untouched theorems + 4 concrete witnesses + 100 real-production mutants + 500K fuzz).
ZSTD_MUTANT_JOBS ?= 16
verify-zstd-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-zstd-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(ZSTD_CHECKED_LEAN_FILES) bench/verify/zstd_checked/zstd_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/zstd_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite zstd-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/zstd_checked/ZstdCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/zstd_checked/ZstdCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite zstd --lean "$$LEAN_BIN" --jobs $(ZSTD_MUTANT_JOBS) --fuzz-iters 500000

# Checked LZ4 Frame Format v1.6.4 + Skippable Frames + xxHash32 + Compressed Block Bounds codec Lean 4.36.0 files (60-root mechanical alien-lean extraction + LZ4 proofs; referenced by verify-lz4-checked).
LZ4_CHECKED_LEAN_FILES := bench/verify/lz4_checked/Lz4CheckedExtracted.lean bench/verify/lz4_checked/Lz4CheckedProof.lean

# Verify lib/lz4_checked Lean 4.36.0 proofs (zero-drift 60-root extraction + universal flags/meta-hygiene/header/xxHash32/block-framing/compressed-block/bomb-caps/skippable/content-checksum/error-hygiene/lz4-valid/encoder-untouched theorems + 4 concrete witnesses + 100 real-production mutants + 500K fuzz).
LZ4_MUTANT_JOBS ?= 16
verify-lz4-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-lz4-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(LZ4_CHECKED_LEAN_FILES) bench/verify/lz4_checked/lz4_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/lz4_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite lz4-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/lz4_checked/Lz4CheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/lz4_checked/Lz4CheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite lz4 --lean "$$LEAN_BIN" --jobs $(LZ4_MUTANT_JOBS) --fuzz-iters 500000

# Checked RFC 9639 FLAC framing, metadata block chain & CRC-8 frame-sync audio codec Lean 4.36.0 files (52-root mechanical alien-lean extraction + FLAC proofs; referenced by verify-flac-checked).
FLAC_CHECKED_LEAN_FILES := bench/verify/flac_checked/FlacCheckedExtracted.lean bench/verify/flac_checked/FlacCheckedProof.lean

# Verify lib/flac_checked Lean 4.36.0 proofs (zero-drift 52-root extraction + universal flags/meta-hygiene/magic/STREAMINFO/meta-chain/SEEKTABLE/VORBIS_COMMENT/PICTURE/CUESHEET/APPLICATION/UTF-8/frame-sync-CRC8/CRC16/error-hygiene/flac-valid/encoder-untouched theorems + 4 concrete witnesses + 101 real-production mutants + 500K fuzz).
FLAC_MUTANT_JOBS ?= 16
verify-flac-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-flac-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(FLAC_CHECKED_LEAN_FILES) bench/verify/flac_checked/flac_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/flac_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite flac-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/flac_checked/FlacCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/flac_checked/FlacCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite flac --lean "$$LEAN_BIN" --jobs $(FLAC_MUTANT_JOBS) --fuzz-iters 500000

# Checked ITU-T T.81 / JFIF 1.02 JPEG validator & 1x1 baseline encoder Lean 4.36.0 files (73-root mechanical alien-lean extraction + JPEG proofs; referenced by verify-jpeg-checked).
JPEG_CHECKED_LEAN_FILES := bench/verify/jpeg_checked/JpegCheckedExtracted.lean bench/verify/jpeg_checked/JpegCheckedProof.lean

# Verify lib/jpeg_checked Lean 4.36.0 proofs (zero-drift 73-root extraction + universal meta/flags/bounds/SOF/MCU/DQT/DHT-Kraft-EOBRUN/SOS-bitplane/mask/fill/encoder theorems + 12 concrete witnesses + 117 real-production mutants + 500K fuzz).
JPEG_MUTANT_JOBS ?= 16
verify-jpeg-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-jpeg-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(JPEG_CHECKED_LEAN_FILES) bench/verify/jpeg_checked/jpeg_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/jpeg_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite jpeg-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/jpeg_checked/JpegCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/jpeg_checked/JpegCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite jpeg --lean "$$LEAN_BIN" --jobs $(JPEG_MUTANT_JOBS) --fuzz-iters 500000

# Checked Bzip2 stream/first-block anti-CVE codec Lean 4.36.0 files (42-root mechanical alien-lean extraction + Bzip2 proofs; referenced by verify-bzip2-checked).
BZIP2_CHECKED_LEAN_FILES := bench/verify/bzip2_checked/Bzip2CheckedExtracted.lean bench/verify/bzip2_checked/Bzip2CheckedProof.lean

# Verify lib/bzip2_checked Lean 4.36.0 proofs (zero-drift 42-root extraction + universal flags/magic/CRC-32/meta-hygiene/header/empty-EOS/first-block-origPtr-Huffman-headroom/empty-encoder-roundtrip theorems + 5 concrete witnesses + 100 real-production mutants + 500K fuzz).
BZIP2_MUTANT_JOBS ?= 16
verify-bzip2-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-bzip2-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(BZIP2_CHECKED_LEAN_FILES) bench/verify/bzip2_checked/bzip2_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/bzip2_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite bzip2-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/bzip2_checked/Bzip2CheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/bzip2_checked/Bzip2CheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite bzip2 --lean "$$LEAN_BIN" --jobs $(BZIP2_MUTANT_JOBS) --fuzz-iters 500000

# Checked OpenType / TrueType SFNT font codec Lean 4.36.0 files (68-root mechanical alien-lean extraction + TTF proofs; referenced by verify-ttf-checked).
TTF_CHECKED_LEAN_FILES := bench/verify/ttf_checked/TtfCheckedExtracted.lean bench/verify/ttf_checked/TtfCheckedProof.lean

# Verify lib/ttf_checked Lean 4.36.0 proofs (zero-drift 68-root extraction + universal flags/meta-hygiene/SFNT-header/table-dir/strict-align-pad/overlap/core-tables/head/maxp-hhea-hmtx/loca-glyf/cmap-fmt0..14-budget-dedup/per-table+whole-font-checksums/trailing/error-hygiene/ttf-valid/encoder-untouched/binary-search theorems + 4 concrete witnesses + 100 real-production mutants + 500K fuzz).
TTF_MUTANT_JOBS ?= 16
verify-ttf-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-ttf-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(TTF_CHECKED_LEAN_FILES) bench/verify/ttf_checked/ttf_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/ttf_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite ttf-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/ttf_checked/TtfCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/ttf_checked/TtfCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite ttf --lean "$$LEAN_BIN" --jobs $(TTF_MUTANT_JOBS) --fuzz-iters 500000

# Checked PE32/PE32+ COFF anti-CVE codec Lean 4.36.0 files (57-root mechanical alien-lean extraction + PE proofs; referenced by verify-pe-checked).
PE_CHECKED_LEAN_FILES := bench/verify/pe_checked/PeCheckedExtracted.lean bench/verify/pe_checked/PeCheckedProof.lean

# Verify lib/pe_checked Lean 4.36.0 proofs (zero-drift 57-root extraction + universal flags/magic/DOS/PE/COFF/Optional-Header/Section-Table/overlap/Data-Directory/W^X/NX+ASLR/overlay/min64-encoder-roundtrip theorems + 6 concrete witnesses + 100 real-production mutants + 500K fuzz).
PE_MUTANT_JOBS ?= 16
verify-pe-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-pe-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(PE_CHECKED_LEAN_FILES) bench/verify/pe_checked/pe_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/pe_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite pe-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/pe_checked/PeCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/pe_checked/PeCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite pe --lean "$$LEAN_BIN" --jobs $(PE_MUTANT_JOBS) --fuzz-iters 500000

# Checked Snappy Raw Block & Framing v1.1 codec Lean 4.36.0 files (47-root mechanical alien-lean extraction + Snappy proofs; referenced by verify-snappy-checked).
SNAPPY_CHECKED_LEAN_FILES := bench/verify/snappy_checked/SnappyCheckedExtracted.lean bench/verify/snappy_checked/SnappyCheckedProof.lean

# Verify lib/snappy_checked Lean 4.36.0 proofs (zero-drift 47-root extraction + universal flags/magic/CRC-32C-mask/meta-hygiene/varint-u32/raw-lit-copy-bounds/raw-validate-guards/comp+uncomp-chunks/frame-dispatch/frame-validate-guards/frame-scan-bounds/encoder-size+untouched+roundtrip/err-msg theorems + 5 concrete witnesses + 100 real-production mutants + 500K fuzz).
SNAPPY_MUTANT_JOBS ?= 16
verify-snappy-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-snappy-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(SNAPPY_CHECKED_LEAN_FILES) bench/verify/snappy_checked/snappy_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/snappy_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite snappy-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/snappy_checked/SnappyCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/snappy_checked/SnappyCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite snappy --lean "$$LEAN_BIN" --jobs $(SNAPPY_MUTANT_JOBS) --fuzz-iters 500000

# Checked Mach-O 64-bit & Universal Fat anti-CVE codec Lean 4.36.0 files (60-root mechanical alien-lean extraction + Mach-O proofs; referenced by verify-macho-checked).
MACHO_CHECKED_LEAN_FILES := bench/verify/macho_checked/MachoCheckedExtracted.lean bench/verify/macho_checked/MachoCheckedProof.lean

# Verify lib/macho_checked Lean 4.36.0 proofs (zero-drift 60-root extraction + universal flags/magic/meta-hygiene/Fat/header/PIE/load-cmd/segment64/section64/W^X/monotonic-overlap/aux/dup-conflict/encoder theorems + 5 concrete witnesses + 100 real-production mutants + 500K property fuzz).
MACHO_MUTANT_JOBS ?= 16
verify-macho-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-macho-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(MACHO_CHECKED_LEAN_FILES) bench/verify/macho_checked/macho_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/macho_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite macho-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/macho_checked/MachoCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/macho_checked/MachoCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite macho --lean "$$LEAN_BIN" --jobs $(MACHO_MUTANT_JOBS) --fuzz-iters 500000

# Checked SQLite3 header/Page-1 B-tree anti-CVE codec Lean 4.36.0 files (45-root mechanical alien-lean extraction + SQLite3 proofs; referenced by verify-sqlite-checked).
SQLITE_CHECKED_LEAN_FILES := bench/verify/sqlite_checked/SqliteCheckedExtracted.lean bench/verify/sqlite_checked/SqliteCheckedProof.lean

# Verify lib/sqlite_checked Lean 4.36.0 proofs (zero-drift 45-root extraction + universal flags/page-size/magic/meta-hygiene/header/db-fields/Page-1-B-tree/freeblock-chain/bitmap-equiv/cell-pointer-non-overlap/empty-encoder-roundtrip theorems + concrete witnesses + 100 real-production mutants + 500K fuzz).
SQLITE_MUTANT_JOBS ?= 16
verify-sqlite-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-sqlite-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(SQLITE_CHECKED_LEAN_FILES) bench/verify/sqlite_checked/sqlite_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/run-mutants.aln bench/verify/sqlite_checked/mutants.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite sqlite-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/sqlite_checked/SqliteCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/sqlite_checked/SqliteCheckedProof.lean; \
	./bench/verify/run-mutants.aln --suite sqlite --lean "$$LEAN_BIN" --jobs $(SQLITE_MUTANT_JOBS) --fuzz-iters 500000

# Checked Ogg RFC 3533 anti-CVE codec Lean 4.36.0 files (47-root mechanical alien-lean --typed extraction + Ogg proofs; referenced by verify-ogg-checked).
OGG_CHECKED_LEAN_FILES := bench/verify/ogg_checked/OggCheckedExtracted.lean bench/verify/ogg_checked/OggCheckedProof.lean

# Verify lib/ogg_checked Lean 4.36.0 proofs (zero-drift 47-root extraction + universal flags/magic/CRC-32/framing/BOS/EOS/single-stream/seqno/lacing/granule/single-page-encoder-roundtrip theorems + 5 concrete witnesses + 100 real-production mutants + 500K fuzz).
OGG_MUTANT_JOBS ?= 16
verify-ogg-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-ogg-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(OGG_CHECKED_LEAN_FILES) bench/verify/ogg_checked/ogg_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/ogg_checked/test-ogg-mutants.aln; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite ogg-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/ogg_checked/OggCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/ogg_checked/OggCheckedProof.lean; \
	./bench/verify/ogg_checked/test-ogg-mutants.aln --lean "$$LEAN_BIN" --jobs $(OGG_MUTANT_JOBS) --fuzz-iters 500000

# Checked ISO/IEC 14496-12 ISO BMFF / MP4 / MOV / fMP4 anti-CVE codec Lean 4.36.0 files (75-root mechanical alien-lean --typed extraction + MP4 proofs; referenced by verify-mp4-checked).
MP4_CHECKED_LEAN_FILES := bench/verify/mp4_checked/Mp4CheckedExtracted.lean bench/verify/mp4_checked/Mp4CheckedProof.lean

# Verify lib/mp4_checked Lean 4.36.0 proofs (zero-drift 75-root typed extraction + universal flags/4CC/box-header/largesize/size0/uuid/ftyp/mvhd/tkhd/mdhd/hdlr/stbl/stsc/ctts/stz2/stco/co64/container-caps/faststart/isom-brand/min-encoder-payload-identity theorems + 5 concrete witnesses + 100 real-production mutants + 500K fuzz).
MP4_MUTANT_JOBS ?= 16
verify-mp4-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-mp4-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(MP4_CHECKED_LEAN_FILES) bench/verify/mp4_checked/mp4_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/mp4_checked/test-mp4-mutants.aln; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite mp4-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/mp4_checked/Mp4CheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/mp4_checked/Mp4CheckedProof.lean; \
	./bench/verify/mp4_checked/test-mp4-mutants.aln --lean "$$LEAN_BIN" --jobs $(MP4_MUTANT_JOBS) --fuzz-iters 500000

# Checked libpcap 2.4 / PCAPNG 1.0 anti-CVE codec Lean 4.36.0 files (54-root mechanical alien-lean --typed extraction + PCAP proofs; referenced by verify-pcap-checked).
PCAP_CHECKED_LEAN_FILES := bench/verify/pcap_checked/PcapCheckedExtracted.lean bench/verify/pcap_checked/PcapCheckedProof.lean

# Verify lib/pcap_checked Lean 4.36.0 proofs (zero-drift 54-root --typed extraction + universal flags/magic/classic-2.4/PCAPNG-1.0/SHB/IDB/EPB/SPB/ISB/PB0x02/per-IDB-snaps/zero-pad4/TLV-options/monotonic-ts/classic-encoder-roundtrip theorems + 2 end-to-end witnesses + 100 real-production mutants + 500K fuzz).
PCAP_MUTANT_JOBS ?= 16
verify-pcap-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-pcap-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(PCAP_CHECKED_LEAN_FILES) bench/verify/pcap_checked/pcap_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/pcap_checked/test-pcap-mutants.aln; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite pcap-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/pcap_checked/PcapCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/pcap_checked/PcapCheckedProof.lean; \
	./bench/verify/pcap_checked/test-pcap-mutants.aln --lean "$$LEAN_BIN" --jobs $(PCAP_MUTANT_JOBS) --fuzz-iters 500000

# Checked Ethernet II / 802.1Q VLAN / IPv4 / IPv6 / TCP / UDP / ICMPv4 / ICMPv6 anti-CVE codec Lean 4.36.0 files (51-root mechanical alien-lean --typed extraction + network packet proofs; referenced by verify-net-pkt-checked).
NET_PKT_CHECKED_LEAN_FILES := bench/verify/net_pkt_checked/NetPktCheckedExtracted.lean bench/verify/net_pkt_checked/NetPktCheckedProof.lean

# Verify lib/net_pkt_checked Lean 4.36.0 proofs (zero-drift 51-root extraction + universal flags/meta/RFC-1071-checksum/Ethernet/VLAN/IPv4/IPv6/RH0/fragment/order/TCP/UDP/ICMP/NoNext/payload-bounds/encoder-roundtrip theorems + 3 concrete witnesses + 102 real-production mutants + 500K fuzz).
NET_PKT_MUTANT_JOBS ?= 16
verify-net-pkt-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-net-pkt-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(NET_PKT_CHECKED_LEAN_FILES) bench/verify/net_pkt_checked/net_pkt_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/net_pkt_checked/test-net-pkt-mutants.aln; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite net-pkt-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/net_pkt_checked/NetPktCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/net_pkt_checked/NetPktCheckedProof.lean; \
	./bench/verify/net_pkt_checked/test-net-pkt-mutants.aln --lean "$$LEAN_BIN" --jobs $(NET_PKT_MUTANT_JOBS) --fuzz-iters 500000

# PostgreSQL v3 framing, encoder and admission-policy contracts.
PGWIRE_MUTANT_JOBS ?= 4
PGWIRE_CHECKED_LEAN_FILES := bench/verify/pgwire_checked/PgwireCheckedExtracted.lean bench/verify/pgwire_checked/PgwireCheckedProof.lean
verify-pgwire-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean}"; \
	[ -x "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean)"; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo 'Lean 4.36.0 required' >&2; exit 1; }; \
	./bench/verify/check-lean-extraction.aln --suite pgwire-checked; \
	for file in $(PGWIRE_CHECKED_LEAN_FILES); do \
		./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file "$$file"; \
	done; \
	./bench/verify/pgwire_checked/fuzz-pgwire.aln; \
	./bench/verify/pgwire_checked/test-pgwire-mutants.aln --lean "$$LEAN_BIN" --jobs $(PGWIRE_MUTANT_JOBS)

# Checked RFC 3550 / RFC 8285 / RFC 5761 RTP + RTCP codec (#44): 50 typed roots, 9 fuel-bound lemmas, 9 bridges, 27 public proofs.
RTP_RTCP_CHECKED_LEAN_FILES := bench/verify/rtp_rtcp_checked/RtpRtcpCheckedExtracted.lean bench/verify/rtp_rtcp_checked/RtpRtcpCheckedProof.lean

# Verify lib/rtp_rtcp_checked Lean 4.36.0 proofs (zero-drift 50-root --typed extraction + 23 universal theorems covering flags/demux/RTP-v2/CSRC/RFC5761-mux/RFC8285-1B-2B-ext/padding/RTCP-compound-SR-RR-SDES-BYE-APP-FB-XR/RFC3550-s6.1/meta[4]-SSRC-guard/meta[6]/encoder-canary-payload-and-universal-roundtrip + 4 concrete witnesses incl. PT=96 roundtrip + 100 non-equivalent real-production mutants + 500K fuzz + 10K raw random sweep).
RTP_RTCP_MUTANT_JOBS ?= 2
verify-rtp-rtcp-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-rtp-rtcp-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(RTP_RTCP_CHECKED_LEAN_FILES) bench/verify/rtp_rtcp_checked/rtp_rtcp_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/rtp_rtcp_checked/test-rtp-rtcp-mutants.aln; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite rtp-rtcp-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/rtp_rtcp_checked/RtpRtcpCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/rtp_rtcp_checked/RtpRtcpCheckedProof.lean; \
	./bench/verify/rtp_rtcp_checked/test-rtp-rtcp-mutants.aln --lean "$$LEAN_BIN" --jobs $(RTP_RTCP_MUTANT_JOBS) --fuzz-iters 500000

# Checked RFC 7932 Brotli stream, window (WBITS), meta-block & decompression-bomb anti-CVE codec (#45) Lean 4.36.0 files (43-root mechanical alien-lean --typed extraction + Brotli proofs; referenced by verify-brotli-checked).
BROTLI_CHECKED_LEAN_FILES := bench/verify/brotli_checked/BrotliCheckedExtracted.lean bench/verify/brotli_checked/BrotliCheckedProof.lean

# Verify lib/brotli_checked Lean 4.36.0 proofs (zero-drift 43-root --typed extraction + universal flags/WBITS-10..24/reserved-0x11/MNIBBLES/MLEN/MSKIPLEN/zero-padding/max-blocks/max-uncompressed/compressed-header/uncompressed-encoder-header-and-canary theorems + concrete round-trip & error witnesses + 100 real-production mutants + 500K fuzz + 10K raw sweep).
BROTLI_MUTANT_JOBS ?= 16
verify-brotli-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-brotli-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(BROTLI_CHECKED_LEAN_FILES) bench/verify/brotli_checked/brotli_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/brotli_checked/test-brotli-mutants.aln; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite brotli-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/brotli_checked/BrotliCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/brotli_checked/BrotliCheckedProof.lean; \
	./bench/verify/brotli_checked/test-brotli-mutants.aln --lean "$$LEAN_BIN" --jobs $(BROTLI_MUTANT_JOBS) --fuzz-iters 500000

# Checked TIFF 6.0 & EXIF IFD cycle-free hardened codec Lean 4.36.0 files (mechanical alien-lean --typed extraction + TIFF proofs; referenced by verify-tiff-checked).
TIFF_CHECKED_LEAN_FILES := bench/verify/tiff_checked/TiffCheckedExtracted.lean bench/verify/tiff_checked/TiffCheckedProof.lean

# Checked codec 46: 74 typed roots; 2 Lean files, 52 public / 140 total theorems.
# 30 universal guards and steps, 4 witnesses, 9 extracted *_spec fuel-bound lemmas and 9 bridges.
# 100 production mutants, 500K structured cases and 10K raw inputs.
TIFF_MUTANT_JOBS ?= 2
verify-tiff-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-tiff-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(TIFF_CHECKED_LEAN_FILES) bench/verify/tiff_checked/tiff_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/tiff_checked/test-tiff-mutants.aln; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite tiff-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/tiff_checked/TiffCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/tiff_checked/TiffCheckedProof.lean; \
	./bench/verify/tiff_checked/test-tiff-mutants.aln --lean "$$LEAN_BIN" --jobs $(TIFF_MUTANT_JOBS) --fuzz-iters 500000

# MQTT 3.1.1 / 5.0: strict framing, allocation probes, typed extraction, kernel and runtime mutation checks.
MQTT_CHECKED_LEAN_FILES := bench/verify/mqtt_checked/MqttCheckedExtracted.lean bench/verify/mqtt_checked/MqttCheckedProof.lean
MQTT_MUTANT_JOBS ?= 4
verify-mqtt-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean)"; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo 'MQTT requires Lean 4.36.0' >&2; exit 1; }; \
	for file in $(MQTT_CHECKED_LEAN_FILES) bench/verify/mqtt_checked/mqtt_roots.txt; do test -s "$$file"; done; \
	probe=$$(mktemp -d); trap 'rm -rf "$$probe"' EXIT; \
	for opt in -O1 -O2; do \
		./build/alien --lib-dir lib --file tests/stdlib/checked/mqtt_checked_test.aln --strict-types --caps none $$opt --out-elf "$$probe/check"; \
		"$$probe/check" --call main | grep -q MQTT_CHECKED_OK; \
		for n in 10000 99999; do \
			stats=$$("$$probe/check" --call gc-probe --args "($$n)" --gc-stats 2>&1); \
			echo "$$stats" | grep -qx "$$n"; \
			bytes=$${stats#*ALLOC_BYTES=}; bytes=$${bytes%% *}; \
			case "$$bytes" in ''|*[!0-9]*) exit 1;; esac; \
			if [ "$$n" = 10000 ]; then initial=$$bytes; else test "$$initial" = "$$bytes"; fi; \
		done; echo "[PASS] MQTT $$opt: valid and malformed reuse, 0 B allocation delta"; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite mqtt-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/mqtt_checked/MqttCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/mqtt_checked/MqttCheckedProof.lean; \
	./bench/verify/mqtt_checked/fuzz-mqtt.aln; \
	build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/mqtt_checked/test-mqtt-mutants.aln --lean "$$LEAN_BIN" --jobs $(MQTT_MUTANT_JOBS)

# Checked codec 47: Parquet PAR1 footer and pages. Lean 4.36.0, 154 typed roots, 143 public / 187 total theorems.
PARQUET_CHECKED_LEAN_FILES := bench/verify/parquet_checked/ParquetCheckedExtracted.lean bench/verify/parquet_checked/ParquetCheckedProof.lean

# Recheck the committed Arrow files, extraction, proofs, 100 direct kills and 500K + 2.4K + 10K fuzz cases.
PARQUET_MUTANT_JOBS ?= 4
verify-parquet-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-parquet-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(PARQUET_CHECKED_LEAN_FILES) bench/verify/parquet_checked/parquet_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/parquet_checked/test-parquet-mutants.aln; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	probe=$$(mktemp -d); trap 'rm -rf "$$probe"' EXIT; \
	for opt in -O1 -O2; do \
		./build/alien --lib-dir lib --file tests/stdlib/checked/parquet_checked_test.aln --strict-types --caps none $$opt --out-elf "$$probe/check"; \
		"$$probe/check" --call main | grep -q PARQUET_CHECKED_OK; \
		[ "$$($$probe/check --call extension-fixture --file-arg tests/data/parquet/flat_plain_v1.parquet)" = t ]; \
		[ "$$($$probe/check --call guard-sweep --args '(255)')" = 0 ]; \
		echo "[PASS] $$opt: both extension vectors and guard sweep"; \
	done; \
	for name in encodings_snappy_v1 encodings_v2 flat_dict_snappy_v2 flat_plain_v1 groups_crc_v2 gzip_v1 lz4_raw_v1 nested_snappy_v1 nested_v2 zstd_v2; do \
		file="tests/data/parquet/$$name.parquet"; \
		[ "$$("$$probe/check" --call arrow-fixture --file-arg "$$file")" = t ] || { echo "ERROR: rejected $$file" >&2; exit 1; }; \
	done; echo "[PASS] 10/10 committed Arrow fixtures"; \
	[ "$$("$$probe/check" --call boundary-fixture --file-arg tests/data/parquet/wide_32_v2.parquet)" = t ]; \
	echo "[PASS] PyArrow 32-column V2 boundary"; \
	./bench/verify/check-lean-extraction.aln --suite parquet-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/parquet_checked/ParquetCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/parquet_checked/ParquetCheckedProof.lean; \
	./bench/verify/parquet_checked/test-parquet-mutants.aln --lean "$$LEAN_BIN" --jobs $(PARQUET_MUTANT_JOBS) --fuzz-iters 500000

# Checked EBML v1 RFC 8794 & Matroska/WebM anti-CVE codec Lean 4.36.0 files (mechanical alien-lean --typed extraction + EBML proofs; referenced by verify-ebml-checked).
EBML_CHECKED_LEAN_FILES := bench/verify/ebml_checked/EbmlCheckedExtracted.lean bench/verify/ebml_checked/EbmlCheckedProof.lean

# Verify lib/ebml_checked Lean 4.36.0 proofs (zero-drift extraction + universal VINT/header/Segment/Info/Tracks/TrackEntry/Cluster/BlockGroup/SimpleBlock-lacing/policy/single-track-encoder-size-canary-payload theorems + concrete encoder-to-validator round-trip, lacing, and anti-CVE witnesses + 100 real-production mutants + 500K structured + 10K raw + 10K prefix-seeded fuzz + host ffmpeg/ffprobe interop).
EBML_MUTANT_JOBS ?= 2
verify-ebml-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-ebml-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(EBML_CHECKED_LEAN_FILES) bench/verify/ebml_checked/ebml_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/ebml_checked/test-ebml-mutants.aln; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite ebml-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/ebml_checked/EbmlCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/ebml_checked/EbmlCheckedProof.lean; \
	./bench/verify/ebml_checked/test-ebml-mutants.aln --lean "$$LEAN_BIN" --jobs $(EBML_MUTANT_JOBS) --fuzz-iters 500000

# Fixed-length RESP2 and RESP3 pipelines, canonical encoder images and real production mutations.
RESP_CHECKED_LEAN_FILES := bench/verify/resp_checked/RespCheckedExtracted.lean bench/verify/resp_checked/RespCheckedProof.lean
RESP_MUTANT_JOBS ?= 4
verify-resp-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-$$(command -v lean || true)}"; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-resp-checked requires Lean 4.36.0" >&2; exit 1; }; \
	./bench/verify/check-lean-extraction.aln --suite resp-checked; \
	for proof in $(RESP_CHECKED_LEAN_FILES); do \
		./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file "$$proof"; \
	done; \
	./bench/verify/resp_checked/test-resp-mutants.aln --lean "$$LEAN_BIN" --jobs $(RESP_MUTANT_JOBS)

# PDF 1.0-2.0 classic framing: 115 typed roots, 27 fuel-bound lemmas and 8 AVal bridges.
# Lean checks termination of the recursive definitions via termination_by/decreasing_by.
PDF_CHECKED_LEAN_FILES := bench/verify/pdf_checked/PdfCheckedExtracted.lean bench/verify/pdf_checked/PdfCheckedProof.lean

# Check 20 universal contracts and 6 concrete witnesses (including the flags=14 round-trip),
# then require 100 direct proof failures and run 500,000 fuzz iterations.
PDF_MUTANT_JOBS ?= 2
verify-pdf-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-pdf-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(PDF_CHECKED_LEAN_FILES) bench/verify/pdf_checked/pdf_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/pdf_checked/test-pdf-mutants.aln; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite pdf-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/pdf_checked/PdfCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/pdf_checked/PdfCheckedProof.lean; \
	./bench/verify/pdf_checked/test-pdf-mutants.aln --lean "$$LEAN_BIN" --jobs $(PDF_MUTANT_JOBS) --fuzz-iters 500000

# Checked Apache Arrow IPC Stream & File Format + FlatBuffers hardened validator Lean 4.36.0 files (mechanical alien-lean --typed extraction + Arrow IPC proofs; referenced by verify-arrow-ipc-checked).
ARROW_IPC_CHECKED_LEAN_FILES := bench/verify/arrow_ipc_checked/ArrowIpcCheckedExtracted.lean bench/verify/arrow_ipc_checked/ArrowIpcCheckedProof.lean

# Verify lib/arrow_ipc_checked Lean 4.36.0 proofs (zero-drift --typed extraction + universal bounds/flags/LE/meta/magic/FlatBuffers/version/Schema/Field/RecordBatch/DictionaryBatch/Tensor/compression/File-Footer-Block/Stream-framing/encoder theorems + concrete witnesses + 122 real-production mutants + 500K fuzz + 10K raw sweep).
# The 30 extracted *_spec lemmas are fuel bounds; Lean checks recursion via termination_by/decreasing_by.
# Checked codec 53: 146 roots, 73 public / 177 total theorems, including 40 directly targeted proof statements.
ARROW_IPC_MUTANT_JOBS ?= 2
verify-arrow-ipc-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-arrow-ipc-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(ARROW_IPC_CHECKED_LEAN_FILES) bench/verify/arrow_ipc_checked/arrow_ipc_roots.txt bench/verify/check-lean-extraction.aln bench/verify/extraction_manifest.txt bench/verify/arrow_ipc_checked/test-arrow-ipc-mutants.aln; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/check-lean-extraction.aln --suite arrow-ipc-checked; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/arrow_ipc_checked/ArrowIpcCheckedExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/arrow_ipc_checked/ArrowIpcCheckedProof.lean; \
	./bench/verify/arrow_ipc_checked/test-arrow-ipc-mutants.aln --lean "$$LEAN_BIN" --jobs $(ARROW_IPC_MUTANT_JOBS) --fuzz-iters 500000

# MySQL and MariaDB packets, sequence runs, encoder round trips and real production mutations.
MYSQL_CHECKED_LEAN_FILES := bench/verify/mysql_checked/MysqlCheckedExtracted.lean bench/verify/mysql_checked/MysqlCheckedProof.lean
MYSQL_MUTANT_JOBS ?= 4
verify-mysql-checked: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-mysql-checked requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	./bench/verify/check-lean-extraction.aln --suite mysql-checked; \
	for proof in $(MYSQL_CHECKED_LEAN_FILES); do \
		./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file "$$proof"; \
	done; \
	build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/mysql_checked/test-mysql-mutants.aln --lean "$$LEAN_BIN" --jobs $(MYSQL_MUTANT_JOBS)

# Alien TV Stage-3 x86-64 subset semantics & packed ELF64 Lean 4.36.0 files (referenced by verify-tv-x86 and check-test-hygiene).
TV_X86_LEAN_FILES := bench/verify/tv/x86/X64Syntax.lean bench/verify/tv/x86/X64Decode.lean \
	bench/verify/tv/x86/X64Encode.lean bench/verify/tv/x86/X64Sem.lean \
	bench/verify/tv/x86/X64Elf.lean bench/verify/tv/x86/X64Mir.lean \
	bench/verify/tv/x86/X64Bridge.lean bench/verify/tv/x86/X64MutantsNeg.lean

# Verify H1 clean-room Lean 4.36.0 x86-64 Tier-1 108-opcode codec, LA48 semantics, packed ELF64, concrete MIR proofs, and pinned-model differential harness (0 sorry, standard axioms only).
verify-tv-x86: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$$(command -v lean || true)"; \
	if [ -z "$$LEAN_BIN" ] || ! "$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)'; then \
		if [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
			LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
		fi; \
	fi; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean 4.36.0 not found in PATH or ~/.elan" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-tv-x86 requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(TV_X86_LEAN_FILES); do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/tv/x86/X64MutantsNeg.lean
	@set -eu; PATH="$(TOOL_PATH)" ./tests/tv/tv_x86_model_test.aln

# Run Wave 2A H1 x86-64 differential codec, unmodified real-ELF, runtime-premise, and 44-vector silicon parity tests.
# The last step, on the lowered ACR runtime, is also the first of verify-acr, which CI runs only once a day. Every full CI run has this target.
# It runs only after the model test passed, and compares only on Linux x86-64: elsewhere it says [SKIP], and in CI that fails.
test-tv-x86: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/tv/tv_x86_model_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib bench/verify/acr/check-chaselev-layout.aln

# Alien TV H2 standalone Rideau-Leroy register allocation & CFG reshaping validator Lean 4.36.0 files (referenced by verify-tv-validators and check-test-hygiene).
TV_VALIDATORS_LEAN_FILES := bench/verify/tv/TvCheckAlloc.lean bench/verify/tv/TvCheckAllocNeg.lean \
	bench/verify/tv/TvCheckReshape.lean bench/verify/tv/TvCheckReshapeNeg.lean

# Verify H2 Lean 4.36.0 register allocation & CFG reshaping validator proofs (checkAllocMod_sound + 36/36 AM + checkReshapeMod_sound + 24/24 RM) and native validator suite.
verify-tv-validators: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$$(command -v lean || true)"; \
	if [ -z "$$LEAN_BIN" ] || ! "$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)'; then \
		if [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
			LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
		fi; \
	fi; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean 4.36.0 not found in PATH or ~/.elan" >&2; exit 1; }; \
	"$$LEAN_BIN" --version | grep -Eq 'version 4\.36\.0([,[:space:]]|$$)' || { echo "ERROR: verify-tv-validators requires Lean 4.36.0, found $$("$$LEAN_BIN" --version)" >&2; exit 1; }; \
	for req in $(TV_VALIDATORS_LEAN_FILES); do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/tv/TvCheckAllocNeg.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/tv/TvCheckReshapeNeg.lean; \
	./build/alien-ir-verify --validator-tests

# AlienFSM constrained decoding & speculative tree verifier Lean 4.36.0 files (referenced by verify-fsm and check-test-hygiene).
FSM_LEAN_FILES := bench/verify/fsm/AlienFSM/Spec.lean bench/verify/fsm/AlienFSM/Bitmask.lean \
	bench/verify/fsm/AlienFSM/RollbackSpeculative.lean bench/verify/fsm/AlienFSM/Audit.lean

# Verify AlienFSM Lean 4.36.0 formal proofs (15 headline theorems, 35 public / 44 total, 0 sorry, 0 custom axioms, 0 native_decide),
# then test the gate that it shares with verify-train and verify-dw-gpu.
verify-fsm: build/alien-compiler build/alien build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	for req in $(FSM_LEAN_FILES); do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/fsm/verify_lean.aln; \
	build/alien-run --lib-dir lib --lib-dir bench/verify tests/tooling/verify_lean_gate_test.aln --require-lean

# Proofs over DB commit, recovery and isolation decisions and the compiler's capability masks (extracted from lib/db and
# src/air/xa_air.aln; referenced by verify-core-bind and check-test-hygiene).
CORE_BIND_LEAN_FILES := bench/verify/db/DbProtocolGuardProofs.lean bench/verify/db/DbReplicaRuleProofs.lean \
	bench/verify/db/DbReplicaGroupProofs.lean \
	bench/verify/db/DbWalFrameProofs.lean \
	bench/verify/db/DbPageLayoutProofs.lean bench/verify/db/DbPitrTargetProofs.lean bench/verify/db/DbSsiGuardProofs.lean \
	bench/verify/bound/CapabilityMaskProofs.lean

# Attack the fault gate of bench/verify/bound, then check these proofs, the freshness of their extractions and their
# production faults.
verify-core-bind: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-run --lib-dir lib --lib-dir bench/verify --lib-dir bench/verify/bound tests/tooling/bound_gate_test.aln --jobs "$(VERIFY_JOBS)"; \
	./bench/verify/bound/check-bound-callers.aln --self-test; \
	for f in $(CORE_BIND_LEAN_FILES); do ./bench/verify/run_verify.aln --verify-acr-file "$$f"; done; \
	for s in db-protocol db-replica-rule db-replica-group db-wal-frame db-page-layout db-pitr-target db-ssi capability-mask; do \
		./bench/verify/bound/check-bound-extraction.aln --suite "$$s" --check; \
		./bench/verify/bound/check-bound-extraction.aln --suite "$$s" --mutants --jobs "$(VERIFY_JOBS)"; \
	done

# Verify AlienDB safety proofs (10 contract proofs + model proofs + live alien-lean extracted-code proofs).
verify-db: build/alien-compiler build/alien build/alien-lean build/alien-verify build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	[ -f tests/db/verify_txns.aln ] || { echo "ERROR: missing tests/db/verify_txns.aln" >&2; exit 1; }; \
	[ -f bench/verify/db/AlienDbSafety.lean ] || { echo "ERROR: missing bench/verify/db/AlienDbSafety.lean" >&2; exit 1; }; \
	[ -f bench/verify/db/AlienDbSafetyContract.txt ] || { echo "ERROR: missing bench/verify/db/AlienDbSafetyContract.txt" >&2; exit 1; }; \
	[ -f bench/verify/db/AlienDbExtracted.lean ] || { echo "ERROR: missing bench/verify/db/AlienDbExtracted.lean" >&2; exit 1; }; \
	[ -f bench/verify/db/AlienDbExtractedProof.lean ] || { echo "ERROR: missing bench/verify/db/AlienDbExtractedProof.lean" >&2; exit 1; }; \
	[ -f bench/verify/db/AlienDbExtractedContract.txt ] || { echo "ERROR: missing bench/verify/db/AlienDbExtractedContract.txt" >&2; exit 1; }; \
	build/alien --strict-types --caps none --file tests/db/verify_txns.aln --verify-native --json; \
	build/alien --strict-types --caps none --file tests/db/verify_txns.aln --verify --json; \
	./bench/verify/run_verify.aln --check-crypto-extraction AlienDbExtracted; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/db/AlienDbSafety.lean; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/db/AlienDbExtractedProof.lean

# AlienDB Mobile Lean 4 files (generated extraction, extracted proofs, and pinned model proofs; referenced by verify-db-mobile, verify-domains, and check-test-hygiene).
DB_MOBILE_LEAN_FILES := bench/verify/db_mobile/DbMobileExtracted.lean bench/verify/db_mobile/DbMobileExtractedProof.lean bench/verify/db_mobile/DbMobileProofs.lean

# Verify AlienDB Mobile formal safety & convergence proofs (DbMobileExtracted + DbMobileExtractedProof + DbMobileProofs P1-P6,
# extraction 0-drift + contract check, model prefix SHA-256 + constants pin, and live P1-P6 differential vectors).
verify-db-mobile: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-}"; \
	if [ -z "$$LEAN_BIN" ] && [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	for req in $(DB_MOBILE_LEAN_FILES) bench/verify/db_mobile/DbMobileExtractedContract.txt bench/verify/db_mobile/DbMobileProofs.pins bench/verify/db_mobile/check-db-mobile-extraction.aln bench/verify/db_mobile/check-db-mobile-vectors.aln; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/db_mobile/check-db-mobile-extraction.aln --self-test; \
	./bench/verify/db_mobile/check-db-mobile-vectors.aln --check --lean "$$LEAN_BIN"; \
	./bench/verify/db_mobile/check-db-mobile-vectors.aln --self-test --lean "$$LEAN_BIN"; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/db_mobile/DbMobileExtractedProof.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/db_mobile/DbMobileProofs.lean

# Mobile media Lean 4 files (generated extraction + proofs; referenced by verify-domains and check-test-hygiene).
MEDIA_LEAN_FILES := bench/verify/media/MediaExtracted.lean bench/verify/media/MediaProofs.lean

# Verify mobile media extracted Lean 4 proofs (bench/verify/media/MediaExtracted.lean + MediaProofs.lean, obligations P1-P3).
verify-media: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	for req in $(MEDIA_LEAN_FILES) bench/verify/media/MediaContract.txt; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/media/check-media-extraction.aln --check; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/media/MediaProofs.lean

# Live semantic mutants of the extracted DB, DB Mobile, media, game and Touch proofs, whole and with Lean required. Their test
# suites start the same mutants, but in CI those jobs have no Lean and skip them, so `make verify` runs them here.
# check-test-hygiene pins the six recipes.
verify-db-mutants: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir bench/verify tests/db/db_lean_mutants_test.aln --require-lean --jobs "$(MUTANT_JOBS)"

verify-db-mobile-mutants: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir bench/verify --lib-dir tests/db tests/db_mobile/db_mobile_lean_mutants_suite.aln --require-lean --jobs "$(MUTANT_JOBS)"

verify-media-mutants: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir bench/verify tests/media/media_lean_mutants_test.aln --require-lean --jobs "$(MUTANT_JOBS)"

verify-game-mutants: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/game/game_lean_mutants_test.aln --require-lean --jobs "$(MUTANT_JOBS)"

verify-touch-mutants: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/touch/touch_lean_mutants_test.aln --require-lean --jobs "$(MUTANT_JOBS)"

verify-touch-kit-mutants: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/touch_kit/touch_kit_lean_mutants_test.aln --require-lean --jobs "$(MUTANT_JOBS)"

# Verify AlienDW optimizer & storage proofs (bench/verify/dw/DwOptProofs.lean) and the zone-map pruning proofs over
# lib/dw (DwZonePruneProofs.lean) with a fresh extraction and their production mutant gate.
verify-dw: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	[ -f bench/verify/dw/DwOptProofs.lean ] || { echo "ERROR: missing bench/verify/dw/DwOptProofs.lean" >&2; exit 1; }; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/dw/DwOptProofs.lean; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/dw/DwZonePruneProofs.lean; \
	./bench/verify/bound/check-bound-extraction.aln --suite dw-zone --check; \
	./bench/verify/bound/check-bound-callers.aln --suite dw-zone; \
	./bench/verify/bound/check-bound-extraction.aln --suite dw-zone --mutants --jobs "$(VERIFY_JOBS)"

# Verify AlienPic Wasm Playground safety proofs (bench/verify/playground/PlaygroundGuardProofs.lean) and the node and budget
# guards proved over wh_guard.aln (WhGuardBudgetProofs.lean) with a fresh extraction and their production mutant gate.
verify-playground: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	[ -f bench/verify/playground/PlaygroundGuardProofs.lean ] || { echo "ERROR: missing bench/verify/playground/PlaygroundGuardProofs.lean" >&2; exit 1; }; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/playground/PlaygroundGuardProofs.lean; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/playground/WhGuardBudgetProofs.lean; \
	./bench/verify/app_bind/check-app-bind-extraction.aln --suite playground-guard --check; \
	./bench/verify/app_bind/check-app-bind-extraction.aln --suite playground-guard --mutants --jobs "$(VERIFY_JOBS)"

# AlienTouch extracted Lean 4 files (generated extraction + proofs; referenced by verify-touch, verify-domains, and check-test-hygiene).
TOUCH_LEAN_FILES := bench/verify/touch/TouchExtracted.lean bench/verify/touch/TouchExtractedProof.lean

# AlienTouch Kit extracted Lean 4 files (generated extraction + proofs; referenced by verify-touch-kit, verify-touch, verify-domains, and check-test-hygiene).
TOUCH_KIT_LEAN_FILES := bench/verify/touch_kit/TouchKitExtracted.lean bench/verify/touch_kit/TouchKitExtractedProof.lean

# Verify the Init-only AlienTouch Kit extracted proofs (bench/verify/touch_kit/TouchKitExtractedProof.lean, 22 theorems over 18 kernel roots)
# with the canonical proof gate, including fresh alien-lean extraction drift and clean-scope contract re-check. FAILS, exit 1, if lean is missing.
verify-touch-kit: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	for req in $(TOUCH_KIT_LEAN_FILES) bench/verify/touch_kit/TouchKitExtractedContract.txt; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/touch_kit/TouchKitExtractedProof.lean

# Verify the Init-only AlienTouch proofs (lib/touch/verify_touch_theorems.lean + extracted bench/verify/touch/TouchExtractedProof.lean + verify-touch-kit)
# with the canonical proof gate, including fresh alien-lean extraction drift and clean-scope contract re-check. FAILS, exit 1, if lean is missing.
verify-touch: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	for req in lib/touch/verify_touch_theorems.lean $(TOUCH_LEAN_FILES) bench/verify/touch/TouchExtractedContract.txt; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/run_verify.aln --verify-acr-file lib/touch/verify_touch_theorems.lean; \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/touch/TouchExtractedProof.lean
	@$(MAKE) --no-print-directory verify-touch-kit

# Verify the AlienBrowser security contracts (verify_sec.aln + verify_sec_v18.aln) and theorems (bench/verify/browser/verify_sec_theorems.lean).
# FAILS, exit 1, if lean is missing.
verify-browser: build/alien-compiler build/alien build/alien-verify build/alien-lean build/alien-run lib/browser/verify_sec.aln lib/browser/verify_sec_v18.aln bench/verify/browser/verify_sec_theorems.lean bench/verify/browser/verify_sec_manifest.sha256
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	./build/alien-run --lib-dir lib tests/browser/verify_browser_proofs.aln --require-lean

# Verify the AlienBrowser rendering math proofs (production AST pins, byte-exact extraction, Lean compile with warnings as errors, axiom audit).
verify-browser-render: build/alien-compiler build/alien build/alien-lean build/alien-run bench/verify/browser/BrowserRenderMathExtracted.lean bench/verify/browser/BrowserRenderMath.lean
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN="$${LEAN_BIN:-$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean}"; \
	[ -x "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	./bench/verify/browser/check-browser-render-extraction.aln --check; \
	./bench/verify/run_verify.aln --check-crypto-extraction BrowserRenderMathExtracted; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/browser/BrowserRenderMathExtracted.lean; \
	./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file bench/verify/browser/BrowserRenderMath.lean; \
	build/alien-run --lib-dir lib --lib-dir bench/verify --lib-dir tests/alien_s bench/verify/browser/test-browser-render-mutants.aln --lean "$$LEAN_BIN" --require-lean --jobs $(MUTANT_JOBS)

# AlienGames Lean 4 files (generated extraction + proofs; referenced by verify-game and check-test-hygiene).
GAME_LEAN_FILES := bench/verify/game/GameExtracted.lean bench/verify/game/GameProofs.lean

# Verify AlienGames Lean 4 formal proofs (bench/verify/game/GameExtracted.lean + GameProofs.lean, G-P1..G-P18).
# Fails closed if lean is missing, extraction is stale, or any theorem fails canonical run_verify.aln + GameContract.txt.
verify-game: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	for req in $(GAME_LEAN_FILES) bench/verify/game/GameContract.txt; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	./bench/verify/game/check-game-extraction.aln

# Fail unless bench/verify/contracts/contracts_demo.lean equals a fresh `alien-lean` extraction of contracts_demo.aln (shared by
# verify-contracts and verify-domains).
CONTRACTS_FRESH_SH = CD_TMP=$$(mktemp -d); trap 'rm -rf "$$CD_TMP"' EXIT; trap 'exit 1' HUP INT TERM; \
	./build/alien-lean --file bench/verify/contracts/contracts_demo.aln --module ContractsDemo --out "$$CD_TMP/contracts_demo.lean" >/dev/null; \
	cmp -s "$$CD_TMP/contracts_demo.lean" bench/verify/contracts/contracts_demo.lean || { echo "ERROR: bench/verify/contracts/contracts_demo.lean is stale (run build/alien-lean --file bench/verify/contracts/contracts_demo.aln --module ContractsDemo --out bench/verify/contracts/contracts_demo.lean)" >&2; exit 1; }; \
	echo "[OK] bench/verify/contracts/contracts_demo.lean matches a fresh extraction of contracts_demo.aln"

# Verify the auto-extracted contract proofs: contracts_demo.lean must be a fresh extraction of contracts_demo.aln,
# then the canonical proof gate audits every public theorem. FAILS, exit 1, if lean is missing.
verify-contracts: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	$(CONTRACTS_FRESH_SH); \
	./bench/verify/run_verify.aln --verify-acr-file bench/verify/contracts/contracts_demo.lean

# Single-file domain proof gates that verify-domains runs in parallel (each also has its own standalone target:
# verify-web-core, verify-wave6, verify-wave7, verify-wave75, verify-wave8, verify-db, verify-db-mobile, verify-media, verify-dw, verify-playground, verify-browser, verify-touch, verify-touch-kit, verify-contracts).
VERIFY_DOMAIN_FILES := bench/verify/web/AlienWebSafety.lean bench/verify/web/AlienWebWave6Safety.lean \
	bench/verify/web/AlienWebWave7Safety.lean bench/verify/web/AlienWebWave75Safety.lean \
	bench/verify/web/AlienWebWave8Safety.lean bench/verify/web/WebHeaderGuardProofs.lean \
	bench/verify/db/AlienDbSafety.lean bench/verify/db/AlienDbExtractedProof.lean \
	bench/verify/db_mobile/DbMobileExtractedProof.lean bench/verify/db_mobile/DbMobileProofs.lean bench/verify/media/MediaProofs.lean \
	bench/verify/dw/DwOptProofs.lean bench/verify/dw/DwZonePruneProofs.lean bench/verify/playground/PlaygroundGuardProofs.lean \
	bench/verify/playground/WhGuardBudgetProofs.lean bench/verify/audio_rt/NativePlanProofs.lean \
	bench/verify/browser/verify_sec_theorems.lean lib/touch/verify_touch_theorems.lean \
	bench/verify/touch/TouchExtractedProof.lean bench/verify/touch_kit/TouchKitExtractedProof.lean \
	bench/verify/contracts/contracts_demo.lean

# Run every single-file domain proof gate concurrently (VERIFY_JOBS workers) after one run_verify pre-build and the
# contracts_demo.lean freshness check. FAILS, exit 1, if lean is missing or any gate rejects its file.
verify-domains: build/alien-compiler build/alien build/alien-verify build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN_BIN=""; \
	if [ -x "$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean" ]; then \
		LEAN_BIN="$$HOME/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean"; \
	fi; \
	[ -n "$$LEAN_BIN" ] || LEAN_BIN="$$(command -v lean || true)"; \
	[ -n "$$LEAN_BIN" ] || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	export PATH="$$(dirname "$$LEAN_BIN"):$$PATH"; \
	for req in $(VERIFY_DOMAIN_FILES) $(DB_MOBILE_LEAN_FILES) $(MEDIA_LEAN_FILES) $(TOUCH_LEAN_FILES) $(TOUCH_KIT_LEAN_FILES) lib/browser/verify_sec.aln lib/browser/verify_sec_v18.aln bench/verify/db/AlienDbExtracted.lean bench/verify/db/AlienDbExtractedContract.txt bench/verify/db/AlienDbSafetyContract.txt bench/verify/db_mobile/DbMobileExtractedContract.txt bench/verify/db_mobile/DbMobileProofs.pins bench/verify/db_mobile/check-db-mobile-extraction.aln bench/verify/db_mobile/check-db-mobile-vectors.aln bench/verify/media/MediaContract.txt bench/verify/touch/TouchExtractedContract.txt bench/verify/touch_kit/TouchKitExtractedContract.txt bench/verify/web/AlienWebWave7Safety.pins tests/web/w7_vectors.sexp bench/verify/web/AlienWebWave8Safety.pins tests/web/w8_vectors.sexp; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	build/alien-run --lib-dir lib --build-only bench/verify/run_verify.aln >/dev/null; \
	$(CONTRACTS_FRESH_SH); \
	./build/alien-run --lib-dir lib bench/verify/db_mobile/check-db-mobile-extraction.aln --self-test; \
	./build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/bound/check-bound-extraction.aln --suite dw-zone --check; \
	./build/alien-run --lib-dir lib --lib-dir bench/verify --lib-dir bench/verify/app_bind bench/verify/bound/check-bound-callers.aln --suite dw-zone; \
	LEAN_BIN="$$LEAN_BIN" ./build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/bound/check-bound-extraction.aln --suite dw-zone --mutants --jobs "$(VERIFY_JOBS)"; \
	./build/alien-run --lib-dir lib bench/verify/db_mobile/check-db-mobile-vectors.aln --check --lean "$$LEAN_BIN"; \
	./build/alien-run --lib-dir lib bench/verify/db_mobile/check-db-mobile-vectors.aln --self-test --lean "$$LEAN_BIN"; \
	./build/alien-run --lib-dir lib tests/browser/verify_browser_proofs.aln --require-lean --extracted-only --lean "$$LEAN_BIN"; \
	printf '%s\n' $(VERIFY_DOMAIN_FILES) | LEAN_BIN="$$LEAN_BIN" xargs -d '\n' -P "$(VERIFY_JOBS)" -I{} sh -c 'echo "[verify-domains] $$1"; ./bench/verify/run_verify.aln --lean "$$LEAN_BIN" --verify-acr-file "$$1" || { echo "ERROR: proof gate rejected $$1" >&2; exit 255; }' _ {}; \
	./bench/verify/app_bind/check-app-bind-extraction.aln --suite web-header --check; \
	./bench/verify/app_bind/check-app-bind-extraction.aln --suite web-header --mutants --jobs "$(VERIFY_JOBS)" --lean "$$LEAN_BIN"; \
	./bench/verify/app_bind/check-app-bind-extraction.aln --suite playground-guard --check; \
	./bench/verify/app_bind/check-app-bind-extraction.aln --suite playground-guard --mutants --jobs "$(VERIFY_JOBS)" --lean "$$LEAN_BIN"

OS_TYPED_EXTRACT_LEAN_FILES := bench/verify/os/typed_extract/OsRefKernelTypedExtracted.lean bench/verify/os/typed_extract/OsRefKernelTypedProofs.lean bench/verify/os/typed_extract/OsSpecTypedExtracted.lean bench/verify/os/typed_extract/OsSpecTypedProofs.lean bench/verify/os/typed_extract/OsIpcCapTypedExtracted.lean bench/verify/os/typed_extract/OsIpcCapTypedProofs.lean bench/verify/os/typed_extract/OsFsFlashJournalTypedExtracted.lean bench/verify/os/typed_extract/OsFsFlashJournalTypedProofs.lean bench/verify/os/typed_extract/OsFsWireTypedExtracted.lean bench/verify/os/typed_extract/OsFsWireTypedProofs.lean bench/verify/os/typed_extract/OsBootKeystoreTypedExtracted.lean bench/verify/os/typed_extract/OsBootKeystoreTypedProofs.lean bench/verify/os/typed_extract/OsNetHardeningTypedExtracted.lean bench/verify/os/typed_extract/OsNetHardeningTypedProofs.lean

# Verify the AlienOS Layer-0 microkernel Lean 4 formal proofs in bench/verify/os/ (Init-only, 0 sorry,
# 0 custom axioms, 100% #print axioms audited), the pure-Alien --verify extraction of os_spec_extract.aln,
# and the --typed extracted OsRefKernelTyped / OsSpecTyped / OsIpcCapTyped refinement proof suites in parallel.
# FAILS, exit 1, if lean is missing from PATH.
verify-os: build/alien-compiler build/alien build/alien-lean build/alien-verify build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-run --lib-dir lib tests/run_os_formal_test.aln --require-lean; \
	build/alien-run --lib-dir lib bench/verify/os/typed_extract/run_os_typed_verify.aln --only os --jobs "$(VERIFY_JOBS)"

# Verify all 7 AlienOS --typed extracted Lean 4 proof suites in parallel (OsRefKernelTyped, OsSpecTyped,
# OsIpcCapTyped, OsFsFlashJournalTyped, OsFsWireTyped, OsBootKeystoreTyped, OsNetHardeningTyped:
# 0-drift re-extraction from canonical lib/os/*.aln + os_spec_extract.aln; pinned Lean 4.36.0;
# Init-only lean -DwarningAsError=true; 100% #print axioms audited + negative fail-closed self-tests).
verify-os-typed-extract: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	for req in $(OS_TYPED_EXTRACT_LEAN_FILES); do [ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; done; \
	build/alien-run --lib-dir lib bench/verify/os/typed_extract/run_os_typed_verify.aln --only all --self-test --jobs "$(VERIFY_JOBS)"

# Verify the extracted Typed Alien-S refinement proofs and the x86-64 TSO / ARMv8 release-acquire SMP proofs in
# bench/verify/os/extract/ (0-drift re-extraction, static anti-cheating scan, Init-only lean -DwarningAsError=true,
# 100% #print axioms audited). FAILS, exit 1, if lean is missing from PATH.
verify-os-extract: build/alien-compiler build/alien build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-run --lib-dir lib tests/run_os_extract_lean_test.aln --require-lean

# Verify the extracted unified_x64 Typed Alien-S refinement proofs (Cap32 one-shot/ABA, VirtIO-GPU trusted overlay,
# linear moved-page IPC, D4a 8/16-bit VirtIO/IOAPIC ring bounds) in bench/verify/os/extract/ (0-drift re-extraction,
# tail & mid-file mutation rejection, Init-only lean -DwarningAsError=true, 45/45 #print axioms audited).
verify-os-unified-extract: build/alien-compiler build/alien build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-run --lib-dir lib tests/os/run_os_unified_extract_test.aln --require-lean

# Verify the Typed Alien-S extracted Lean 4 proof suites in bench/verify/alien_s/ (0-drift live
# alien-lean --alien-s --check on AlienSModel/ExtractedA64Hal/ExtractedRuntimeLeaves, isolated LEAN_PATH,
# Init-only import scan, lean --tstack=8192 -DwarningAsError=true, 100% #print axioms audited).
# FAILS, exit 1, if lean is missing from PATH.
verify-alien-s-extract: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	./bench/verify/run_verify.aln --alien-s-extract

# Verify Alien's unified Dual-Body Verified Hardware-Leaf convention across all 12 families
# (crypto, audio_rt, media_mobile, ml, alien_s): manifest & switch-token audit, 57 planted-fault
# negative self-tests + 16 positive/skip controls, live multi-tier HW-vs-portable A/B parity, and Lean 4 DualBodyLeafContract.
verify-hw-leaves: build/alien-compiler build/alien build/alien-run $(MLM_BUILD)/include/ampk.h $(MLM_BUILD)/include/module.modulemap
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	./tools/scripts/verify_hw_leaves.aln --full --with-lean

# Verify the AlienOS Capstone Lean 4 compositional bridge proofs (C1..C7) in
# bench/verify/os/OsCapstoneBridge.lean (0-drift extraction, canonical scan, static audit,
# Init-only lean -DwarningAsError=true < 30 s, 24/24 #print axioms audited).
verify-os-capstone: build/alien-compiler build/alien build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-run --lib-dir lib tests/os/run_os_capstone_verify_test.aln --require-lean

# Verify the AlienFS Proven Access Lean 4 proofs (bench/verify/os/{OsAccessExtracted,OsAccessSafety,
# OsAccessObligations,AlienOsAccessCert}.lean: 0-drift re-extraction from lib/os/access.aln, byte-exact
# cert freshness, static gate, lean -DwarningAsError=true, 100% #print axioms, negative mutation tests,
# plus A1..A16 and AOSP1/AOSBS1 runtime parity). FAILS, exit 1, if lean is missing from PATH.
# Run standalone native AlienFS runtime, crash-consistency, fast-log, GC & AlienPic demo suite (no Lean required).
test-alienfs: build/alien-compiler build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib tests/os/fs/run_alienfs_test.aln && \
	build/alien-run --lib-dir lib tests/os/fs/run_alienfs_fuzz_test.aln

test-alienfs-hw-storage: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib tests/run_alienfs_hw_storage_test.aln

test-alienfs-hw-storage-release: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib tests/run_alienfs_hw_storage_test.aln --require-flash --require-kvm --require-footprint

ALIENFS_MODULARITY_BASE_REF ?=
ifdef ALIENFS_MODULARITY_BASE_REF
ALIENFS_MODULARITY_BASE_REF_RAW = $(value ALIENFS_MODULARITY_BASE_REF)
export ALIENFS_MODULARITY_BASE_REF_RAW
ALIENFS_MODULARITY_BASE_ARGS := --base-ref "$$ALIENFS_MODULARITY_BASE_REF_RAW"
else
ALIENFS_MODULARITY_BASE_ARGS :=
endif
test-alienfs-modularity: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/fs/run_os_fs_modularity_test.aln --require-git-base $(ALIENFS_MODULARITY_BASE_ARGS)

# Run opt-in AlienFS extension suite (os_fs_crypto, os_fs_crypto_aosk, os_fs_query, os_fs_sync, os_fs_compat; no Lean required).
test-alienfs-extensions: build/alien-compiler build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib tests/os/fs/run_alienfs_extensions_test.aln

# Run persistent Desktop AlienFS + AOSYNC1 Merkle Space Sync suite (pure + Node >= 24 Wasm32 E2E when supported Node is present; skips Node honestly when absent or < 24).
test-alienfs-desktop-sync: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib tests/os/fs/run_alienfs_desktop_sync_test.aln && \
	build/alien --acr --lib-dir lib --file tests/os/fs/run_alienfs_net_sync_live_test.aln

# Run the no-skip real-browser (Playwright/Chromium) desktop release gate: the interactive desktop journey plus the persistence suite
# (strict IDB CAS/intent/reload, cross-tab Web Lock, Dedicated Worker OPFS) run with --require-browser; fails without node or Chromium.
test-os-desktop-browser: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	NODE_BIN=$$(command -v node 2>/dev/null || true); [ -n "$$NODE_BIN" ] || { echo "[FAIL] test-os-desktop-browser: node not found"; exit 1; }; \
	d=$$(mktemp -d); trap 'rm -rf "$$d"' EXIT; \
	ALIEN_DESKTOP_DIST="$$d" build/alien-run --lib-dir lib examples/alien_os/desktop/build_desktop.aln; \
	NODE_BIN="$$NODE_BIN" ALIEN_DESKTOP_DIST="$$d" ALIEN_REQUIRE_BROWSER=1 build/alien-run --lib-dir lib tests/web/desktop_e2e_test.aln --require-browser; \
	NODE_BIN="$$NODE_BIN" ALIEN_REQUIRE_BROWSER=1 build/alien-run --lib-dir lib tests/web/desktop_fs_sync_e2e.aln --browser-only --require-browser

.PHONY: test-alienfs-footprint
test-alienfs-footprint: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib tests/run_alienfs_footprint_test.aln

# Run AlienFS native x86-64 -O2, Wasm32 Node v24 & Typed Alien-S S2 vs C11 -O3 benchmarks, refreshing alienfs_results.json and SVGs.
bench-alienfs: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib bench/alien_os/alienfs_bench.aln

verify-alienfs: build/alien-compiler build/alien build/alien-lean build/alien-run build/alien-ir-verify
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-run --lib-dir lib tests/os/fs/run_os_access_test.aln --require-lean; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/os/OsFsFlashJournalSafety.lean; \
	build/alien-run --lib-dir lib bench/verify/os/typed_extract/run_os_typed_verify.aln --only alienfs --jobs "$(VERIFY_JOBS)"; \
	build/alien-run --lib-dir lib bench/verify/os/run_flash_journal_model_check.aln --check; \
	build/alien-run --lib-dir lib tests/os/fs/run_alienfs_test.aln; \
	build/alien-run --lib-dir lib tests/os/fs/run_alienfs_extensions_test.aln; \
	build/alien-run --lib-dir lib tests/os/fs/run_alienfs_wasm_test.aln; \
	build/alien-run --lib-dir lib bench/alien_os/alienfs_bench.aln --check; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/fs/run_os_fs_modularity_test.aln $(ALIENFS_MODULARITY_BASE_ARGS)

# Verify the AlienOS whole-OS composed Proven Access layer (bench/verify/os/{OsWholeSystemExtracted,
# OsWholeSystemSafety,OsWholeSystemObligations,AlienOsWholeSystemCert}.lean: 0-drift re-extraction from
# lib/os/whole_mods/whole_access.aln, byte-exact cert freshness, static gate, exact Lean 4.36.0, -DwarningAsError=true,
# 100% #print axioms, mutation tests, scalar parity, AOSW1 negative manifests, T0/T1/T1-Enc 0 B modularity).
# FAILS, exit 1, if lean is missing.
# AlienKey Vault Lean 4 files (bench/verify/vault/*; zero edits in bench/verify/os/).
VAULT_LEAN_FILES := bench/verify/vault/OsVaultExtracted.lean bench/verify/vault/OsVaultLockDag.lean bench/verify/vault/AlienOsVaultCert.lean bench/verify/vault/OsVaultSafety.lean bench/verify/vault/OsVaultObligations.lean bench/verify/vault/OsVaultSmExtracted.lean bench/verify/vault/OsVaultStateSafety.lean bench/verify/vault/OsVaultV2Extracted.lean bench/verify/vault/OsVaultV2Safety.lean bench/verify/vault/OsVaultV2SmExtracted.lean bench/verify/vault/OsVaultV2StateSafety.lean bench/verify/vault/OsVaultPqExtracted.lean bench/verify/vault/OsVaultPqSafety.lean bench/verify/vault/OsVaultExtExtracted.lean bench/verify/vault/OsVaultExtSafety.lean

# Run AlienKey Vault tests (Lean-free fast path: witnesses, ABI/policy codecs, 44 mutants, 0 B modularity).
test-os-vault: build/alien-compiler build/alien build/alien-lean build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib --lib-dir bench/verify tests/run_os_vault_access_test.aln; \
	build/alien-run --lib-dir lib tests/os/vault/run_os_vault_store_test.aln; \
	build/alien-run --lib-dir lib tests/os/vault/run_os_vault_broker_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/vault/run_os_vault_integrations_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/vault/run_os_vault_v2_test.aln; \
	build/alien-run --lib-dir lib tests/os/vault/run_os_vault_fuzz_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/vault/run_os_vault_modularity_test.aln; \
	build/alien-run --lib-dir lib bench/alien_os/alienvault_bench.aln --check

# Verify AlienKey Vault Lean 4 formal proofs (bench/verify/vault/*, 9 files, 139 public / 159 total, 0 sorry).
verify-alienvault: build/alien-compiler build/alien build/alien-lean build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	for req in $(VAULT_LEAN_FILES); do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	build/alien-run --lib-dir lib --lib-dir bench/verify tests/run_os_vault_access_test.aln --require-lean; \
	build/alien-run --lib-dir lib tests/os/vault/run_os_vault_store_test.aln; \
	build/alien-run --lib-dir lib tests/os/vault/run_os_vault_broker_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/vault/run_os_vault_integrations_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/vault/run_os_vault_v2_test.aln --require-lean; \
	build/alien-run --lib-dir lib tests/os/vault/run_os_vault_fuzz_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/vault/run_os_vault_modularity_test.aln; \
	build/alien-run --lib-dir lib bench/alien_os/alienvault_bench.aln --check

verify-os-whole-access: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	[ -f bench/verify/whole_v2/OsWholeSystemSafetyV2.lean ] || { echo "ERROR: missing bench/verify/whole_v2/OsWholeSystemSafetyV2.lean" >&2; exit 1; }; \
	[ -f bench/verify/whole_v3/OsWholeSystemSafetyV3.lean ] || { echo "ERROR: missing bench/verify/whole_v3/OsWholeSystemSafetyV3.lean" >&2; exit 1; }; \
	[ -f bench/verify/whole_v4/OsWholeSystemV4Extracted.lean ] || { echo "ERROR: missing bench/verify/whole_v4/OsWholeSystemV4Extracted.lean" >&2; exit 1; }; \
	[ -f bench/verify/whole_v4/OsWholeSystemSafetyV4.lean ] || { echo "ERROR: missing bench/verify/whole_v4/OsWholeSystemSafetyV4.lean" >&2; exit 1; }; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/whole_v4/OsWholeSystemV4Extracted.lean; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/whole_v4/OsWholeSystemSafetyV4.lean; \
	build/alien-run --lib-dir lib tests/os/run_os_whole_access_test.aln --require-lean $(ALIENFS_MODULARITY_BASE_ARGS); \
	build/alien-run --lib-dir lib tools/os_whole_audit.aln --canonical --check bench/verify/os/AlienOsWholeSystemCert.lean

# Lean-free subset (--no-lean: Lean is never invoked): kernel discipline, auditor canonical passes, negative manifests,
# scalar parity, modularity.
test-os-whole-access: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib tests/os/run_os_whole_access_test.aln --no-lean $(ALIENFS_MODULARITY_BASE_ARGS); \
	build/alien-run --lib-dir lib tests/os/os_ref_lookup_test.aln

# Verify the AlienOS boot, package and keystore Lean 4 proofs (bench/verify/os/{OsBootAccessExtracted,
# OsBootAccessSafety,OsBootAccessObligations,AlienOsBootCert}.lean: frozen companion inventory and 0-drift
# re-extraction from lib/os/boot_mods/boot_access.aln, byte-exact cert emission from lib/os/boot_mods/boot_cert.aln, static gate,
# lean -DwarningAsError=true, 100% #print axioms, byte-exact Appendix D witnesses, runtime mutation gate, B0
# bounds and B4/B15/B16/B22 sequences, negative tests), then tests/os/boot/run_os_bpk_codec_test.aln (the boot-pkg codecs,
# BlobRef streaming, SIG-HYBRID-1, the boot KDF, the os_init policy checks and tools/scripts/alien-pkg.aln against
# every Appendix C vector they own), then tests/os/boot/run_os_vboot_test.aln (lib/os/boot_mods/boot_ctl.aln AOSC codec, selection,
# transitions, BootBackend execution over the shared AlienFS NOR SimMedia fixture, FloorPort sequencing, anchor-copy
# planner, and lib/os/keystore_mods/keystore_be.aln + lib/os/keystore_mods/keystore_sim.aln), then tests/os/boot/run_os_keystore_tpm_s1_test.aln
# (lib/os/keystore_mods/keystore_tpm_wire.aln and lib/os/keystore_mods/keystore_tpm_s1.aln Appendix B.12 conformance vectors, CS-7 ct-eq,
# creation checks, Section 6.2 (i)-(v) verification, 10-step PROVISION and crash cuts over an in-process TCG TPM 2.0
# emulator; external reference TPM simulator hostile-transport validation remains pending), then
# tests/os/boot/run_os_stage1_commit_test.aln (Appendix B.13 BootHandoff and secret-page wire codecs, Section 6.5 static
# ET_EXEC ELF64 admission across 13 negative classes, lib/os/boot_mods/boot_commit.aln StoreStatusWord/HealthToken/C2..C6/R0/
# phase-2 formatter, and examples/alien_os/boot_stage1/{stage1.aln,stage1_test.aln} Steps 0..10 end to end), then
# tests/os/boot/run_os_keystore_tpm_test.aln and tests/os/boot/run_os_keystore_test.aln (lib/os/keystore_mods/keystore_tpm.aln runtime TPM 2.0
# MODE-VENDOR sessions/pacing/hostile-transport/os_hal_rot_drv bridge and lib/os/keystore.aln KeystoreCap broker,
# opaque crypto_safe key hierarchy, Root 21/ONESHOT, BootOutcome & Section 8.6 AoskAnchor/genesis), then
# tests/os/boot/run_os_init_test.aln (lib/os/boot_mods/boot_policy.aln + lib/os/boot_mods/boot_policy_wire.aln companion decoders, lib/os/init.aln
# supervisor core, lib/os/init_pkg.aln verified launch gate/X19-M13/X19-M7/resource broker, and alien-pkg companion/
# strict-runtime CLI), then tests/os/boot/run_os_bpk_modularity_test.aln (Section 2.1/2.2/2.3 module LOC caps, One-Reader AST
# closure rules across all 9 profiles & 17 negative probes, recursive dotted shadow scan, 10 ELF64 -g .symtab extent
# probes incl. real stage1.aln & T2-native-noTPM, Stage 1 binary tree-shaken trap/module audit, byte-exact Wasm32
# Table/name/Element/trampoline/strip-parity audit, live Node.js run, and env -i isolated bpk-scoped CRYPTO_HITS=0
# check + 10 git fixtures; pass BPK_MODULARITY_BASE_REF=<ref> to override base ref).
# FAILS, exit 1, if lean is missing.
BPK_MODULARITY_BASE_REF ?=
ifdef BPK_MODULARITY_BASE_REF
BPK_MODULARITY_BASE_REF_RAW = $(value BPK_MODULARITY_BASE_REF)
export BPK_MODULARITY_BASE_REF_RAW
BPK_MODULARITY_BASE_ARGS := --base-ref "$$BPK_MODULARITY_BASE_REF_RAW"
else
BPK_MODULARITY_BASE_ARGS :=
endif
verify-alienboot: build/alien-compiler build/alien build/alien-lean build/alien-run build/alien-ir-verify build/alien-pkg
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-run --lib-dir lib tests/os/run_os_boot_access_test.aln --require-lean; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/boot/run_os_boot_sm_test.aln --require-lean; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/boot/run_os_boot_m5_sm_test.aln --require-lean; \
	build/alien-run --lib-dir lib bench/verify/os/typed_extract/run_os_typed_verify.aln --only boot --jobs "$(VERIFY_JOBS)"; \
	build/alien-run --lib-dir lib bench/verify/os/run_boot_protocol_model_check.aln --check; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/boot/run_os_bpk_codec_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/boot/run_os_boot_blob_ct_test.aln --no-skip; \
	build/alien-run --lib-dir lib tests/os/boot/run_os_bpk_fuzz_test.aln; \
	build/alien-run --lib-dir lib tests/os/boot/run_os_bpk_tcb_mir_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/boot/run_os_vboot_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/boot/run_os_keystore_tpm_s1_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/boot/run_os_stage1_commit_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/boot/run_os_keystore_tpm_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/boot/run_os_keystore_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/boot/run_os_init_test.aln; \
	td=$$(mktemp -d); trap 'rm -rf -- "$$td"' EXIT; \
	build/alien --acr -O2 --lib-dir lib --file tests/os/boot/run_os_keystore_tpm_sim_test.aln --out-elf "$$td/tpm_sim_test"; \
	"$$td/tpm_sim_test"; \
	build/alien --acr -O2 --lib-dir lib --lib-dir tests/os --file tests/os/boot/run_os_bpk_m5_tpm_sim_test.aln --out-elf "$$td/m5_tpm_sim_test"; \
	"$$td/m5_tpm_sim_test"; \
	build/alien --acr -O2 --lib-dir lib --file tests/run_os_bpk_ota_tls_test.aln --out-elf "$$td/ota_tls_test"; \
	"$$td/ota_tls_test"; \
	build/alien-run --lib-dir lib tests/os/boot/run_os_bpk_real_validation_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/boot/run_os_bpk_kvm_test.aln; \
	build/alien-run --lib-dir lib tests/os/boot/run_os_bpk_spine_test.aln; \
	build/alien-run --lib-dir lib tests/os/boot/run_os_bpk_m5_test.aln; \
	build/alien-run --lib-dir lib tests/os/boot/run_os_bpk_modularity_test.aln $(BPK_MODULARITY_BASE_ARGS); \
	build/alien-run --lib-dir lib examples/alien_os/bpk_lab/render_showcase_gif.aln --check

# Run AlienOS Boot, Packages & Keystore native x86-64 -O2, Wasm32 & KVM Stage 1 benchmarks and regenerate bpk_results.json + SVGs.
bench-alienboot: build/alien-compiler build/alien build/alien-run build/alien-ir-verify build/alien-pkg
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib --lib-dir bench/alien_os/wasm bench/alien_os/run_bpk_bench.aln

# Verify the HW-HAL Proven Device Access Lean 4 proofs (bench/verify/os/{OsDevAccessExtracted,OsDevAccessSafety}.lean:
# 0-drift re-extraction from lib/os/dev_access.aln, H1..H27 inventory, static gate, lean -DwarningAsError=true,
# 100% #print axioms, 11 negative mutation tests, plus runtime parity of all 28 roots and Root 1 parity with
# AlienFS os-acc-chain-alive). FAILS, exit 1, if lean is missing from PATH.
verify-alienhal: build/alien-compiler build/alien build/alien-lean build/alien-run build/alien-ir-verify
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-run --lib-dir lib tests/os/run_os_dev_access_test.aln --require-lean; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/hal/run_alienhal_platform_test.aln; \
	build/alien-run --lib-dir lib tests/os/hal/run_os_hal_core_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/hal/run_alienhal_rot_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/hal/run_alienhal_bus_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/hal/run_alienhal_brokers_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/hal/run_alienhal_flash_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/hal/run_alienhal_auth_rng_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/hal/run_alienhal_drivers_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/hal/run_alienhal_integration_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/hal/run_os_hal_capstone_a64_test.aln; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/hal/run_os_hal_freestanding_t0_test.aln

# Verify the AlienOS desktop decision kernel (Track osh-1), R1+R2 wrapper state machines, Section 3.3/4.2/7.7
# protocol state machines, and Section 5/8 compositor & media state machines: runtime witnesses, AOSD1 golden vector,
# and Lean 4 gates over OsUiAccess* + AlienOsDesktopCert + OsUiHwSm* + OsUiProtoSm* + OsUiMediaSm* + OsUiCompositor*.
verify-os-ui: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-run --lib-dir lib tests/run_os_ui_access_test.aln --require-lean; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/desktop/run_os_ui_hw_sm_test.aln --require-lean; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/desktop/run_os_ui_proto_sm_test.aln --require-lean; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/desktop/run_os_ui_media_comp_sm_test.aln --require-lean; \
	build/alien-run --lib-dir lib --lib-dir tests/os tests/os/desktop/run_os_ui_v2_sm_test.aln --require-lean; \
	build/alien-run --lib-dir lib tests/os/desktop/run_os_ui_end2end_test.aln --require-lean; \
	TD=$$(mktemp -d); trap 'rm -rf "$$TD"' EXIT; trap 'exit 1' HUP INT TERM; \
	build/alien-run --lib-dir lib examples/alien_os/desktop/desktop_audio_dsp.aln --out-dir "$$TD"; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file "$$TD/alien_audio_dsp.cert.lean"

# Run the AlienOS desktop suite (runtime checks; Lean and KVM gates run when lean / /dev/kvm are available). The AlienFS
# sync test keeps a line of its own, because the AlienFS modularity audit pins that line. It runs only if the rest passed.
test-os-desktop: build/alien-compiler build/alien build/alien-lean build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	d=$$(mktemp -d); trap 'rm -rf "$$d"' EXIT; \
	NODE_BIN=$$(command -v node 2>/dev/null || true); \
	if [ -n "$$NODE_BIN" ]; then set -- \
	--job env NODE_BIN="$$NODE_BIN" build/alien-run --lib-dir lib tests/web/desktop_media_v2_e2e.aln \
	--serial env NODE_BIN="$$NODE_BIN" ALIEN_DESKTOP_DIST="$$d" build/alien-run --lib-dir lib tests/web/desktop_e2e_test.aln \
	--serial env NODE_BIN="$$NODE_BIN" ALIEN_DESKTOP_DIST="$$d" build/alien-run --lib-dir lib tests/web/desktop_vault_e2e_test.aln; \
	else set --; for f in desktop_e2e_test desktop_vault_e2e_test desktop_media_v2_e2e; do echo "[SKIP] tests/web/$$f.aln: node not found"; done; fi; \
	build/alien-run --lib-dir lib --lib-dir tests/acr tests/os/run_os_jobs.aln --self-test; \
	build/alien-run --lib-dir lib --lib-dir tests/acr tests/os/run_os_jobs.aln --jobs "$(OS_TEST_JOBS)" \
	--job env ALIEN_DESKTOP_DIST="$$d" build/alien-run --lib-dir lib examples/alien_os/desktop/build_desktop.aln "$$@" \
	--job build/alien-run --lib-dir lib tests/os/svc/run_os_svc_wasm_test.aln \
	--job build/alien-run --lib-dir lib tests/os/svc/test_os_svc_strict_types.aln \
	--job build/alien-run --lib-dir lib --lib-dir tests/os tests/os/desktop/run_os_desktop_hw_a64_test.aln \
	--job build/alien-run --lib-dir lib tests/os/desktop/run_os_desktop_svc_test.aln \
	--job build/alien-run --lib-dir lib tests/run_os_ui_access_test.aln \
	--job build/alien-run --lib-dir lib --lib-dir tests/os tests/os/desktop/run_os_ui_hw_sm_test.aln \
	--job build/alien-run --lib-dir lib --lib-dir tests/os tests/os/desktop/run_os_ui_proto_sm_test.aln \
	--job build/alien-run --lib-dir lib --lib-dir tests/os tests/os/desktop/run_os_ui_media_comp_sm_test.aln \
	--job build/alien-run --lib-dir lib --lib-dir tests/os tests/os/desktop/run_os_ui_v2_sm_test.aln \
	--job build/alien-run --lib-dir lib tests/os/desktop/run_os_desktop_hw_test.aln \
	--job build/alien-run --lib-dir lib examples/alien_os/desktop/apps/test_desktop_apps.aln \
	--job build/alien-run --lib-dir lib examples/alien_os/desktop/render_showcase_gif.aln --check \
	--job build/alien-run --lib-dir lib --lib-dir examples/alien_os/desktop tests/os/desktop/run_os_desktop_ui_model_test.aln \
	--job build/alien-run --lib-dir lib tests/os/desktop/run_os_pkg_verify_wasm_test.aln \
	--job build/alien-run --lib-dir lib tests/os/ui/run_os_ui_wasm_test.aln \
	--serial build/alien-run --lib-dir lib tests/os/run_os_desktop_dsp_bench_test.aln \
	--serial build/alien-run --lib-dir lib tests/os/desktop/run_os_desktop_test.aln \
	--serial build/alien-run --lib-dir lib --lib-dir tests/os tests/os/desktop/run_os_desktop_hw_kvm_test.aln
	build/alien-run --lib-dir lib tests/os/fs/run_alienfs_desktop_sync_test.aln

# Run the AlienOS /os/ Wasm32 interactive demo suite (pure properties, compiled wasm32-web E2E, Capstone V2/V2.1
# vTPM/KeystoreCap/AOSKBLK1 CoW & NEG-11/NEG-12 checks, CSP hash pins, byte-size ratchets, and optional Chromium E2E)
# and the checks of the boot, package and keystore Wasm32 benchmark.
test-os-wasm: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib examples/alien_os/test_os_fuzz.aln; \
	build/alien-run --lib-dir lib examples/alien_os/test_os_wasm.aln; \
	build/alien-run --lib-dir lib --lib-dir bench/alien_os/wasm tests/os/boot/run_os_bpk_bench_wasm_test.aln; \
	d=$$(mktemp -d); trap 'rm -rf "$$d"' EXIT; \
	build/alien-run --lib-dir lib examples/alien_os/build_os_wasm.aln --out-dir "$$d"; \
	if command -v node >/dev/null 2>&1; then ALIEN_OS_DIST="$$d" build/alien-run --lib-dir lib tests/web/os_wasm_e2e_test.aln; else echo "[SKIP] tests/web/os_wasm_e2e_test.aln: node not found"; fi

# Verify the AlienNet decision-kernel Lean 4 proofs (bench/verify/os/net/{OsNetAccessExtracted,OsNetAccessSafety,
# OsNetAccessObligations,AlienOsNetCert,OsNetAccessBridge}.lean, bench/verify/os/net/OsNetWlV4CompExtracted.lean,
# bench/verify/os/net/OsNetWlV4CompSafety.lean: 0-drift re-extraction from lib/os/net_mods/net_access.aln and lib/os/whole_mods/whole_wl_v4_access.aln,
# byte-exact certificate freshness, N17 AlienFS provenance bridge, lean -DwarningAsError=true, 100% #print axioms,
# mutation tests, constant-time lib/crypto_wl.aln --ct-check-all, plus the runtime kernel, URL, AOSN1, ABI, L2/L3/UDP,
# DNS, NetBroker core, pipeline, FLOW, HTTP/1.1, host TLS/TCP, T2 host-loop, and modularity checks). FAILS, exit 1, if lean is missing.
verify-aliennet: build/alien-compiler build/alien build/alien-lean build/alien-run build/alien-ir-verify
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-ir-verify --lib-dir lib --file lib/crypto_wl.aln --ct-check-all; \
	build/alien-ir-verify --lib-dir lib --arch aarch64 --file lib/crypto_wl.aln --ct-check-all; \
	build/alien-run --lib-dir lib tests/run_os_net_access_test.aln --require-lean; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/os_net_extract/OsNetHardeningExtracted.lean; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/os/net/OsNetHardeningSafety.lean; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/os_net_extract/OsNetHardeningExtractionProofs.lean; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/os_net_extract/OsNetWlSmExtracted.lean; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/os_net_extract/OsNetWlSmExtractionProofs.lean; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/os_net_extract/OsNetWlV4SmExtracted.lean; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/os_net_extract/OsNetWlV4SmExtractionProofs.lean; \
	build/alien-run --lib-dir lib bench/verify/os/typed_extract/run_os_typed_verify.aln --only net --jobs "$(VERIFY_JOBS)"; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_wl_access_test.aln --require-lean; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_wl_v4_access_test.aln --require-lean; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_wl_v4_composition_test.aln --require-lean; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_ble_v4_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_wpa3_v4_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_wl_failover_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_aliennet_l2l3_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_aliennet_dns_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_aliennet_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_aliennet_pipe_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_aliennet_flow_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_proto_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_v3_policy_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_tcp_srv_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_dualstack_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_modularity_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_aliennet_integration_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_aliennet_mock_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_aliennet_flow_exec_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_aliennet_fuzz_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_tcp_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_hal_link_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_browser_tab_test.aln; \
	build/alien-run --lib-dir lib tests/run_os_net_tls_native_test.aln; \
	build/alien-run --lib-dir lib tests/run_os_net_tls_live_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_quic_v1_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_h2_doh_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_wasm_tab_v2_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_e2e_interop_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_fuzz_security_test.aln; \
	build/alien-run --lib-dir lib tests/os/net/run_os_net_freestanding_test.aln --require-lean

# Commands that the OS suites below run side by side (tests/os/run_os_jobs.aln). A --serial command runs alone, after
# the others. The header of that file says which suites need it: load must not be able to break a --job suite.
OS_TEST_JOBS ?= 4

# Run the AlienNet runtime checks only (no Lean): kernel roots, URL grammar, AOSN1, ABI, L2/L3/UDP, DNS, NetBroker core, pipeline, FLOW, HTTP/1.1, host TLS/TCP, T2 host-loop, modularity, native integration, hosted FLOW execution, deterministic mutation fuzzing, native TCP, HW-HAL link/Roughtime, native TLS 1.3 / T1-TLS, and freestanding leaves.
test-aliennet: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	tmp=$$(mktemp -d); trap 'rm -rf "$$tmp"' EXIT; \
	build/alien-run --lib-dir lib --lib-dir tests/acr tests/os/run_os_jobs.aln --self-test; \
	build/alien-run --lib-dir lib --lib-dir tests/acr tests/os/run_os_jobs.aln --jobs "$(OS_TEST_JOBS)" \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_modularity_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_wl_parity_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_freestanding_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_proto_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_aliennet_flow_exec_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_aliennet_mock_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_e2e_interop_test.aln \
	--job build/alien-run --lib-dir lib tests/run_os_net_access_test.aln \
	--job build/alien-run --lib-dir lib tests/run_crypto_wl_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_wl_access_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_wl_v4_access_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_wpa3_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_wpa3_v4_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_ble_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_ble_v4_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_wpan_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_wwan_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_wl_failover_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_wl_e2e_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_wl_v4_composition_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_wl_fuzz_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_wl_lab_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_aliennet_l2l3_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_aliennet_dns_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_aliennet_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_aliennet_pipe_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_aliennet_flow_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_v3_policy_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_tcp_srv_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_dualstack_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_aliennet_integration_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_aliennet_fuzz_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_tcp_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_hal_link_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_browser_tab_test.aln \
	--job build/alien --acr --lib-dir lib --file tests/os/net/run_os_net_v2_transports_test.aln --bin "$$tmp/os_net_v2_transports_test" \
		--then "$$tmp/os_net_v2_transports_test" \
	--job build/alien-run --lib-dir lib tests/run_os_net_tls_live_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_quic_v1_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_h2_doh_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_wasm_tab_v2_test.aln \
	--job build/alien-run --lib-dir lib tests/os/net/run_os_net_fuzz_security_test.aln \
	--job build/alien-run --lib-dir lib bench/alien_os/aliennet_bench.aln --check \
	--job build/alien-run --lib-dir lib bench/os_net/run_bench.aln --check \
	--serial build/alien-run --lib-dir lib tests/run_os_net_tls_native_test.aln

# Run the AlienOS Networking v3 apples-to-apples comparative benchmark suite (Suites 1..4, results.json & 4 SVGs).
bench-aliennet: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib bench/os_net/run_bench.aln; \
	build/alien-run --lib-dir lib bench/os_net/run_bench.aln --check

# Run the HW-HAL core API suites (docs/designs/os/alien-os-hw-hal-design.md Sections 3 and 11): the strict pure build of
# lib/os/hal_mods/hal_types.aln, the pure builds of lib/os/hal_mods/hal_leaf.aln and lib/os/hal_mods/hal_core.aln, the os.hal_types/
# os_hal_core unit and adversarial suite, the layer-1 Typed Alien-S leaf verification and execution suite, the
# modularity suite (profile manifests, import closures, forbidden-import probes, build_hal.aln linked deltas,
# zero-crypto-edit), and the firmware-table parser suite.
# run_os_hal_all.aln holds the module and suite lists and runs at most OS_HAL_JOBS jobs at a time (default 4). It reads
# OS_HAL_JOBS from the environment, where make puts it, so the value is never pasted into the shell.
test-os-hal: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib tests/os/hal/run_os_hal_all.aln $(OS_HAL_A64_ARGS)

# Run the full AlienOS HW-HAL Section 10 benchmark suite (native x86-64 -O2, Typed Alien-S S2 seqlock
# leaf, Wasm32 -O2, C11 -O3 twin, linked-delta footprints, JSON + responsive Light/Dark SVGs).
bench-alienhal: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run -O2 --lib-dir lib bench/alien_os/alienhal_bench.aln

# Run the AlienOS unified SMP + Ring-3 KVM suite (D4a MMIO/ISA MIR gate, pre-KVM ELF64/CLI/file guards,
# Ring-3 AC/DF/UMIP witness, --nosmap/--noumip, watchdog, XSAVE, VirtIO-Blk/Net/GPU/Input, Cap32, IPC, faults).
test-os-unified: build/alien-compiler build/alien-ir-verify build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib tests/os/run_os_unified_test.aln

# Run the AlienOS Capstone Wave-1 full adversarial & positive KVM suite (preflight, offline packer/leaf gates,
# 4-vCPU KVM verified boot + FloorPort + AlienFS persistence + cold reboot, NEG-1/2/3/7D/8, strict VMM CLI).
test-os-capstone: build/alien build/alien-compiler build/alien-ir-verify build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	./build/alien-run --lib-dir lib tests/run_os_capstone_test.aln --require-kvm

# Run the AlienOS Unified AArch64 suite (Tier-1 --strict-unpriv MIR + provenance + bit-for-bit x86-64/AArch64
# execution under qemu-aarch64, Tier-2 freestanding clang EM_AARCH64 compile gate, and A64-T8 honest gating).
test-os-unified-a64: build/alien-compiler build/alien-ir-verify build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	./build/alien-run --lib-dir lib tests/os/run_os_unified_a64_test.aln --require-a64-user
# AlienOS Capstone V2.1 (W1/W2/W3) live KVM vTPM 2.0 CRB, KeystoreCap, AOSKBLK1 CoW & C-PQ1 test suite.
test-os-capstone-v21: build/alien build/alien-compiler build/alien-ir-verify build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	./build/alien-run --lib-dir lib --lib-dir tests/os tests/os/capstone/run_os_capstone_v21_test.aln --require-kvm

# AlienOS Capstone V2.1 real in-guest Post-Quantum Stage-1 (CAPSTONE_PQ_STAGE1=1) & live KVM NEG-13 matrix.
test-os-capstone-pq: build/alien build/alien-compiler build/alien-ir-verify build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	W=$$(mktemp -d "$${TMPDIR:-/dev/shm}/alien_os_capstone_pq.XXXXXX" 2>/dev/null || mktemp -d); \
	trap 'rm -rf "$$W"' EXIT; \
	./build/alien-run --lib-dir lib --lib-dir tests/os tests/os/capstone/run_os_capstone_v21_test.aln --pq --require-kvm "$$W"

# AlienOS Capstone live KVM (V1 + V2.1) -> AOSW1/AOSWS1 Whole-OS Proven Access bridge suite.
test-os-capstone-aosw1: build/alien build/alien-compiler build/alien-ir-verify build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	./build/alien-run --lib-dir lib --lib-dir tests/os tests/os/capstone/run_os_capstone_aosw1_test.aln --require-kvm

# AlienOS Capstone live KVM V2.1 TPM-anchor -> AOSW3 Whole-OS Proven Access V3 audit + 12-case hostile mutation matrix.
test-os-capstone-aosw3: build/alien build/alien-compiler build/alien-ir-verify build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	./build/alien-run --lib-dir lib --lib-dir tests/os tests/os/capstone/run_os_capstone_aosw3_test.aln --require-kvm

# AlienOS Capstone live KVM V2.1 TPM-anchor -> AOSW4 Whole-OS Proven Access V4 host-bound audit + Lean cert + 17-case hostile matrix.
test-os-capstone-aosw4: build/alien build/alien-compiler build/alien-ir-verify build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	./build/alien-run --lib-dir lib --lib-dir tests/os tests/os/capstone/run_os_capstone_aosw4_test.aln --require-kvm

test-os-capstone-dyn-pkg: build/alien build/alien-compiler build/alien-ir-verify build/alien-run build/alien-pkg
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	./build/alien-run --lib-dir lib --lib-dir tests/os tests/os/capstone/run_os_capstone_dyn_pkg_test.aln --require-kvm

# Pure Typed Alien-S web unikernel: --verify-ir build, then live /dev/kvm + vhost-net raw-frame wire conformance
# (1 and 4 vCPUs, poll and halt) inside a private user + network namespace (needs /dev/kvm, /dev/vhost-net, go).
test-os-uk-web: build/alien build/alien-compiler build/alien-ir-verify build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	./build/alien-run --lib-dir lib tests/os/run_os_uk_web_test.aln --require-kvm

# Verify the generic hardware sensor-interlock FSM Lean 4 proof (bench/verify/interlock/InterlockFsm.lean),
# zero-drift extracted proofs and native bridges for the embedded reference kit,
# and compiled-binary equivalence + SHA-256 tamper detection (bench/verify/interlock/interlock_fsm.aln).
verify-interlock: build/alien-compiler build/alien build/alien-run build/alien-lean \
	bench/verify/interlock/InterlockFsm.lean bench/verify/interlock/EmbeddedKitProofs.lean \
	bench/verify/interlock/EmbeddedKitNativeBridges.lean bench/verify/AlienTypedPrelude.lean \
	bench/verify/interlock/DspSignalExtracted.lean bench/verify/interlock/InterlockExtracted.lean \
	bench/verify/interlock/Crc8FrameExtracted.lean bench/verify/interlock/PowerBudgetExtracted.lean
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-run --lib-dir lib tests/os/run_interlock_verify_test.aln --require-lean; \
	build/alien-run --lib-dir lib --lib-dir bench/verify --lib-dir tests/alien_s bench/verify/interlock/test-interlock-mutants.aln --require-lean --jobs $(MUTANT_JOBS)

# Regenerate the checked-in extracted bridge modules (bench/verify/crypto/*Extracted.lean and shared extracted
# modules such as bench/verify/db/AlienDbExtracted.lean) from shipped sources with alien --expand-macros +
# alien-lean --roots (the module/source/roots table lives in run_verify.aln).
crypto-extract: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); export PATH="$(TOOL_PATH)"; \
		./bench/verify/run_verify.aln --crypto-extract; \
		./bench/verify/crypto/check-chacha-ghash-extraction.aln --check

# Verify the crypto Lean 4 proofs bench/verify/crypto/*.lean through `run_verify.aln --verify-acr-file`: the static
# gate, an exact full-module import allowlist, a fresh re-extraction of every extracted bridge module (any stale or
# hand-edited byte fails), dependencies built into an isolated LEAN_PATH, then `lean -DwarningAsError=true` with
# every public theorem axiom-audited. FAILS, exit 1, if lean is missing.
verify-crypto-lean: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/crypto/run_verify_crypto.aln --lean-only

# Re-extract disposable production faults and check both the original proof and a concrete refutation.
.PHONY: verify-crypto-mutants
verify-crypto-mutants: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/crypto/test-crypto-mutants.aln

# Canonical full cryptography CI gate (pure Alien driver tests/crypto/run_verify_crypto.aln):
#   1. All 34 bench/verify/crypto/*.lean files + 2 shared preludes via `run_verify.aln --verify-acr-file` (0 sorry, 100% `#print axioms`)
#      + 10 hand-edited provenance negatives and 11 live extraction drift checks (`check-{mldsa,p256,crypto,aes-poly,
#      chacha-ghash,tls-quic,tls-sansio,noise,slhdsa,asn1-der,quic-ku}-extraction.aln --check`)
#      + 206 live source mutation checks across all 14 extracted outputs (FAILS without lean).
#   2. `tests/run_pkg_test.aln crypto` (14 zero-cap compiles + crypto, scalar25519, ML-KEM, ML-DSA,
#      HPKE/X-Wing, JWKS, P-256 fast path, crypto_safe, Wycheproof/ACVP, Wycheproof corpus, ACVP PQC KATs, SHA-256 and
#      SHA-512 HW parity, linked dudect smoke across -O1/-O2/GC64K/AArch64).
#   3. Remaining tests/crypto/**/*_test.aln (bitsliced AES CT, OS CSPRNG/SecretBuf, live /proc/self/mem SecretSlot
#      zero-residue `secret_slot_residue_test.aln`, HW AEAD v2 via its driver with ALIEN_NO_HW_AEAD=1 and
#      qemu-aarch64, ML-DSA X.509 with live OpenSSL, crypto_safe compile-time misuse rejection + GCM-SIV CT-taint audit).
#   4. dudect positive control (`ct_dudect_harness.aln`).
#   5. All 11 Pure-Alien OpenSSL 3.5+ differential drivers (`tests/crypto/openssl_diff/diff_*.aln` via `--link-exe --link-lib crypto`).
#   6. Two-level CT-taint verifier (`alien-ir-verify --ct-check` via `tests/crypto/constant_time/ct_taint_test.aln`) and the
#      machine-code audit of every hand-emitted crypto leaf (`alien-ir-verify --ct-leaf` via
#      `tests/crypto/constant_time/ct_leaf_audit_test.aln`).
#   7. PQ ACR TLS / QUIC suites (t63_acr_tls_aes256_mldsa_pq, t64_acr_quic_pq_hw_aead; x86-64 + qemu-aarch64).
#   8. Repository crypto footgun audit, strict pure imports, and Web Live import-size budget.
# Set VERIFY_CRYPTO_STRICT=1 to fail on any [SKIP].
verify-crypto: build/alien-compiler build/alien build/alien-lean build/alien-run build/alien-ir-verify
	@set -eu; PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/crypto/run_verify_crypto.aln

# Run the opt-in ACR AArch64 compilation & QEMU verification suite
# QEMU_AARCH64=<path> overrides the qemu-aarch64 lookup (default: /usr/bin, /bin, /usr/local/bin, then PATH).
QEMU_AARCH64 ?=
ACR_A64_ARGS ?=
test-acr-a64: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/acr/run-acr-a64-tests.aln $(if $(QEMU_AARCH64),--qemu "$(QEMU_AARCH64)") $(ACR_A64_ARGS)

# Run the opt-in ACR vs stock air-m4b head-to-head actor benchmark harness
bench-acr: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib bench/acr/run_acr_bench.aln

air-m2-selftest: build/alien-compiler build/alien-compiler-selftest build/alien build/alien-air-eval build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/air/run_air_m2_selftest.aln

air-m3-selftest: build/alien-compiler build/alien-compiler-selftest build/alien build/alien-air-eval build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/air/run_air_m3_selftest.aln

air-m4b-selftest: build/alien-compiler build/alien-compiler-selftest build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/run_air_m4b_selftest.aln

# Compiler-host regressions: >512-form waves reuse one checked image while keeping fresh sandbox limits and state, and
# macros inside if-some, when-some, if-match, when-match and record patterns need no sandbox image at all. The parity
# script checks that sandbox and host expansion give the same bytes, and bounds the work for helpers that no macro calls.
.PHONY: test-umac-batch-image
test-umac-batch-image: build/alien-umac-batch-test build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/compiler/perf/o2_compile_time_parity_test.aln
	build/alien-umac-batch-test --call macro-memo-soundness-selftest
	build/alien-umac-batch-test --call umac-batch-image-selftest
	build/alien-umac-batch-test --call umac-binding-forms-selftest

UMAC_CASES := tests/compiler/selftest/umac_batch_image_cases.aln tests/compiler/selftest/umac_binding_forms_cases.aln tests/compiler/macros/macro_memo_soundness_test.aln
build/alien-umac-batch-test: build/xa_compiler_all.aln $(UMAC_CASES) $(compiler-prereq) | build
	@set -eu; tmp=$$(mktemp -d build/.umac-batch.XXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
	cat build/xa_compiler_all.aln $(UMAC_CASES) > "$$tmp/all.aln"; \
	$(COMPILER) --call $(if $(filter aarch64 arm64,$(HOST_ARCH)),xa-compile-air-a64-to-elf-packed,xa-compile-air-m4b-elf-packed) --aln-file-arg "$$tmp/all.aln" --out-elf "$$tmp/test" -- --compiler-host; \
	mv "$$tmp/test" "$@"

# x86-64 W^X JIT gate: live JIT/sandboxes/defmacro, CLI --jit-aln (x86-64 + aarch64 via qemu-aarch64), PT_NOTE
# capability checks, and the compiler self-hosting defmacro to a fixed point
air-m4b-jit-selftest: build/alien-compiler build/alien-compiler-selftest build/alien build/alien-run build/xa_cli_all.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/air/run_air_m4b_jit_selftest.aln

air-m5a-selftest: build/alien-compiler build/alien-compiler-selftest build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/air/run_air_m5a_selftest.aln

test-air-m5a: build/alien-compiler build/alien-compiler-selftest build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/air/run_air_m5a_selftest.aln

air-m5b-selftest: build/alien-compiler build/alien build/alien-link build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/air/run_air_m5b_selftest.aln

# Feature checks: contracts/trace/profile/driver flags/XAO7/stage0 entry
air-m6-selftest: build/alien-compiler build/alien build/alien-link build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/air/air_m6_features_test.aln

# Self-host: exact Stage-2 == Stage-3 plus Stage-2 manifest/daemon/profile/trace/contracts
air-m6-selfhost: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/air/air_m6_selfhost.aln

# A mutant slice runs only a part of each suite that reads it, so `check` and `verify`, which stand for all of them, refuse it.
# `:=` expands at once, so this stops before any prerequisite runs.
ifneq ($(filter check verify,$(MAKECMDGOALS)),)
MUTANT_SLICE_GUARD := $(if $(ALIEN_MUTANT_SHARD),$(error ALIEN_MUTANT_SHARD=$(ALIEN_MUTANT_SHARD) would skip mutants; unset it for check and verify, or run one verify-*-checked target))
endif

# Run the consolidated full verification gate (test + examples + test-db-mobile + verify, zero duplicate
# runs): the W7 vector check, `alien-runner all` (test + examples + one core run_verify.aln reusing the test-wave
# lean/ir-verify logs, in gate mode so tracked verif_results.json, SVGs and Markdown stay untouched), the AlienDB
# Mobile suites, the domain Lean proof gates (including `verify-tv-x86`, which runs `tv_x86_model_test.aln`), and `test-tv`.
# --skip-verified-lean-gate leaves out one suite, which verify-fsm runs below.
check: all $(SELFTEST_COMPILER_DEP) $(if $(DARWIN_HOST),stage0-smoke)
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/gen-w7-vectors.aln --check
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/gen-w8-vectors.aln --check
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" UPDATE_BENCH_DOCS=0 CC="$(CC)" MAKE="$(MAKE)" build/alien-runner all --skip-verified-lean-gate
	@$(MAKE) --no-print-directory test-db-mobile test-alienfs-desktop-sync check-diffusion
	@UPDATE_BENCH_DOCS=0 $(MAKE) --no-print-directory verify-acr verify-tv verify-ml verify-crypto verify-mvc verify-domains verify-browser-render verify-zstd verify-codec verify-f32-math verify-swiss-map verify-wire-checked verify-dns-checked verify-ws-checked verify-asn1-checked verify-quic-checked verify-tls13-checked verify-http2-checked verify-cbor-checked verify-proto-checked verify-msgpack-checked verify-jwt-checked verify-http1-checked verify-uri-checked verify-pem-checked verify-x509-checked verify-cose-checked verify-multipart-checked verify-ssh-checked verify-elf-checked verify-png-checked verify-tar-checked verify-zip-checked verify-gzip-checked verify-xaoa-checked verify-gif-checked verify-wav-checked verify-bmp-checked verify-webp-checked verify-zstd-checked verify-lz4-checked verify-flac-checked verify-jpeg-checked verify-bzip2-checked verify-xz-checked verify-ttf-checked verify-pe-checked verify-snappy-checked verify-macho-checked verify-sqlite-checked verify-ogg-checked verify-mp4-checked verify-pcap-checked verify-net-pkt-checked verify-rtp-rtcp-checked verify-pgwire-checked verify-brotli-checked verify-tiff-checked verify-mqtt-checked verify-parquet-checked verify-ebml-checked verify-pdf-checked verify-resp-checked verify-arrow-ipc-checked verify-mysql-checked verify-tv-x86 verify-tv-validators verify-fsm verify-os verify-os-extract verify-os-unified-extract verify-os-capstone verify-alienboot verify-os-ui verify-audio-rt verify-game verify-ml-mobile verify-diffusion verify-alienfs verify-os-whole-access verify-alienvault verify-otel
	@set -eu; _miss=""; \
	for _t in as ld objdump qemu-aarch64 node; do \
		PATH="$$PATH:$$HOME/bin:/usr/local/bin" command -v "$$_t" >/dev/null 2>&1 || _miss="$$_miss $$_t"; \
	done; \
	if [ -z "$$_miss" ]; then \
		UPDATE_BENCH_DOCS=0 $(MAKE) --no-print-directory test-tv; \
	else \
		echo "[SKIP] check: skipping test-tv runtime-oracle matrix (missing optional tool(s):$$_miss); verify-tv Lean proof gate ran above"; \
	fi

# Run pure-Alien differential fuzzer with Lean 4 oracle
fuzz: all
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-runner fuzz

# Native ML utilities are opt-in and do not change the core tools build.
ALN_TOOLS_COMPILER ?= build/alien
ALN_TOOLS_BACKEND ?=
ALN_TOOL_NAMES := aln_ckpt_tool aln_scorecard_report aln_recsys_runner
ALN_TOOL_BINS := $(addprefix build/aln/,$(ALN_TOOL_NAMES))
ALN_TOOL_LIBS := $(wildcard lib/*.aln lib/*.als lib/*_mods/*.aln lib/*_mods/*.als) lib/ml/math_pure.aln
# The model server is an ACR HTTP front plus an engine process that links the in-process ML runtime.
ALN_SERVE_BINS := build/aln/aln_serve_daemon build/aln/aln_serve_engine
ALN_TOOLS_RECSYS ?= $(ML_RT_BUILD)/alien-recsys-e2e

.PHONY: build-aln-tools test-aln-tools
build-aln-tools: $(ALN_TOOL_BINS) $(ALN_SERVE_BINS)

build/aln/%: tools/aln/%.aln $(ALN_TOOLS_COMPILER) $(ALN_TOOLS_BACKEND) $(ALN_TOOL_LIBS) | build
	@mkdir -p build/aln
	"$(ALN_TOOLS_COMPILER)" $(if $(ALN_TOOLS_BACKEND),--compiler "$(abspath $(ALN_TOOLS_BACKEND))") -O2 --lib-dir lib --file "$<" --bin "$@"

build/aln/aln_serve_daemon: tools/aln/aln_serve_daemon.aln $(ALN_TOOLS_COMPILER) $(ALN_TOOLS_BACKEND) $(ALN_SERVE_LIBS) | build
	@mkdir -p build/aln
	"$(ALN_TOOLS_COMPILER)" $(if $(ALN_TOOLS_BACKEND),--compiler "$(abspath $(ALN_TOOLS_BACKEND))") --acr -O2 --lib-dir lib --file "$<" --bin "$@"

# --link-exe links through the host C compiler driver; run the engine with LD_LIBRARY_PATH=$(ML_RT_BUILD).
build/aln/aln_serve_engine: tools/aln/aln_serve_engine.aln $(ALN_TOOLS_COMPILER) $(ALN_TOOLS_BACKEND) $(ALN_SERVE_LIBS) $(ML_RT_BUILD)/libalien_ml_rt.so | build
	@command -v cc >/dev/null 2>&1 || { printf '[SKIP] build-aln-tools: cc not found (aln_serve_engine)\n'; exit 1; }
	@mkdir -p build/aln
	"$(ALN_TOOLS_COMPILER)" $(if $(ALN_TOOLS_BACKEND),--compiler "$(abspath $(ALN_TOOLS_BACKEND))") -O2 --lib-dir lib --file "$<" \
		--link-exe "$@" --link-lib alien_ml_rt --link-dir "$(abspath $(ML_RT_BUILD))"

ML_LEAF_ALIEN ?= build/alien
ML_LEAF_VERIFIER ?= build/alien-ir-verify
ML_LEAF_ALIEN_DEP := $(if $(findstring /,$(ML_LEAF_ALIEN)),$(ML_LEAF_ALIEN),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ML_LEAF_ALIEN)" ] && [ -x "$$d/$(ML_LEAF_ALIEN)" ]; then printf '%s' "$$d/$(ML_LEAF_ALIEN)"; break; fi; done),$(ML_LEAF_ALIEN)))
ML_LEAF_VERIFIER_DEP := $(if $(findstring /,$(ML_LEAF_VERIFIER)),$(ML_LEAF_VERIFIER),$(or $(shell IFS=:; for d in $$PATH; do [ -z "$$d" ] && d=.; if [ -f "$$d/$(ML_LEAF_VERIFIER)" ] && [ -x "$$d/$(ML_LEAF_VERIFIER)" ]; then printf '%s' "$$d/$(ML_LEAF_VERIFIER)"; break; fi; done),$(ML_LEAF_VERIFIER)))
ML_RECSYS_LEAF_TOOL_KEY := $(ML_LEAF_ALIEN_DEP)|$(ML_LEAF_VERIFIER_DEP)|$(MACOS_MINOS)
ML_RECSYS_LEAF_TOOL_STAMP := $(ML_RT_BUILD)/.rt_recsys_e2e_leaves.tools

.PHONY: ml-recsys-leaf-tools-force
ml-recsys-leaf-tools-force:

$(ML_RECSYS_LEAF_TOOL_STAMP): ml-recsys-leaf-tools-force
	@set -eu; mkdir -p $(ML_RT_BUILD); \
	cur=$$(cat "$@" 2>/dev/null || true); \
	if [ "$$cur" != "$(ML_RECSYS_LEAF_TOOL_KEY)" ]; then printf '%s' "$(ML_RECSYS_LEAF_TOOL_KEY)" > "$@"; fi

$(ML_RT_BUILD)/rt_recsys_e2e_leaves.o: $(ML_RT_DIR)/rt_recsys_e2e_leaves.aln $(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln $(ML_LEAF_ALIEN_DEP) $(ML_LEAF_VERIFIER_DEP) $(ML_W4_LEAF_COMP_DEPS) $(ML_RECSYS_LEAF_TOOL_STAMP) | build/alien-run
	@set -eu; mkdir -p $(ML_RT_BUILD); \
	$(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./build/alien-run --lib-dir lib $(ML_RT_DIR)/kernels/build_fs_leaf_obj.aln \
	  --src "$<" --quoted-def xa-rs-e2e-leaves-src --visibility hidden $(ML_W4_LEAF_MINOS_ARGS) --out "$@" \
	  --alien "$(ML_LEAF_ALIEN_DEP)" --verifier "$(ML_LEAF_VERIFIER_DEP)"; \
	touch -c -- "$@"

# Pure Alien at -Os: dispatch does not need the larger -O2 binary, and the static runtime already dominates the
# footprint. --link-exe uses the host compiler driver only as a linker, while CUDA, cuBLASLt and NCCL stay dlopen dependencies.
$(ML_RT_BUILD)/alien-recsys-e2e: $(ML_RT_DIR)/rt_aln/engines/engine_recsys_e2e_main.aln $(wildcard $(ML_RT_DIR)/rt_aln/engines/engine_recsys_e2e*.aln) $(ML_KERNEL_ALN_SRCS) $(ALN_TOOL_LIBS) $(ALN_TOOLS_COMPILER) $(ALN_TOOLS_BACKEND) Makefile
	@set -eu; $(ML_CHECK_NO_SYMLINK_BUILD_SH); \
	if [ -L "$@" ] || [ -d "$@" ]; then echo "ERROR: symlinked or directory output refused: $@" >&2; exit 1; fi; \
	mkdir -p $(ML_RT_BUILD)
	"$(ALN_TOOLS_COMPILER)" $(if $(ALN_TOOLS_BACKEND),--compiler "$(abspath $(ALN_TOOLS_BACKEND))") -Os --lib-dir lib --lib-dir $(ML_RT_DIR)/kernels --lib-dir $(ML_RT_DIR)/kernels/emit_train_mods --lib-dir $(ML_RT_DIR)/rt_aln/engines --file "$<" --link-exe "$@" --link-lib dl

test-aln-tools: build-aln-tools $(ALN_TOOLS_RECSYS) build/alien-run build/alien-compiler
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ALIEN_COMPILER="$(if $(ALN_TOOLS_BACKEND),$(abspath $(ALN_TOOLS_BACKEND)),$(ALIEN_COMPILER))" \
		build/alien-run --lib-dir lib --lib-dir tests/multi_target tools/aln/test_sbce_edge_work.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/aln/test_aln_tools.aln build/aln "$(ALN_TOOLS_RECSYS)" "$(abspath $(ML_RT_BUILD))" "$(ALN_TOOLS_COMPILER)"

# Fast (about 5 s) check that compiler/web/multi_target tests and Lean proofs are wired with zero orphans or verify: duplicates,
# and that the crypto coverage manifest lists every export and extracted root (about 3 s of it, no Lean).
check-test-hygiene: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir tests/acr tools/scripts/check-test-hygiene.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/tooling/tool_inputs_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/crypto/test-crypto-mutants.aln --coverage-only

# Pure-Alien end-to-end verification of tools/repo-template/ (hook install, valid push, and all fail-closed checks).
test-repo-template: build/alien-compiler build/alien build/alien-run build/alien-fmt build/alien-test
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/repo_template/repo_template_test.aln

# Fail-closed CI coverage gate: verifies workflow mirror parity, every Makefile test-* target is wired in CI or
# hardware/subset allowlisted, and every tests/<domain>/ directory with .aln files is exercised by a test-* target.
# Also replays a stalled package mirror against the package steps of fourteen jobs (about ten seconds, no network).
# Also checks that the Lean shard plan runs every `verify` prerequisite and mutant slice exactly once.
# Also runs the script of the `changes` job offline: whatever it cannot tell must route to the full matrix.
# Also checks that `make test` runs each test file, or that tools/ci/make_test_allowlist.sexp says what runs it instead.
check-ci-coverage: build/alien-run build/alien-runner
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/ci/check_ci_coverage.aln --self-test
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/tooling/apt_stall_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/ci/plan_lean_shards.aln --self-test
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/ci/check_ci_coverage.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/ci/check_make_test_coverage.aln --self-test
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/ci/check_make_test_coverage.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/ci/changes_job_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/ci/nightly_start_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/tooling/runner/quick_db_skip_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib --lib-dir tools/ci tests/tooling/runner/ci_db_once_test.aln

# Fast zero-Lean parallel extraction-drift gate covering 100% of mechanically extracted Lean files and scripts.
# Respects JOBS / VERIFY_JOBS and LEAN_EXTRACT_ARGS (e.g., --files, --changed-from, --verify-affected-lean).
LEAN_EXTRACT_ARGS ?=
check-lean-extraction: build/alien-compiler build/alien build/alien-run build/alien-lean
	@set -eu; $(SCRIPT_CACHE_SH); \
	_ej="$${JOBS:-$(VERIFY_JOBS)}"; \
	PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib bench/verify/check-lean-extraction.aln --jobs "$$_ej" $(LEAN_EXTRACT_ARGS)

# Pure-Alien fail-closed pre-commit & pre-push gate (`origin/main..HEAD`; also invoked by `.githooks/pre-commit` & `.githooks/pre-push`).
PRE_PUSH_BASE ?= origin/main
export PRE_PUSH_BASE
check-pre-push: build/alien-compiler build/alien build/alien-run build/alien-fmt build/alien-lean
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/check_pre_push.aln --self-test
	@set -eu; $(SCRIPT_CACHE_SH); out=$$(PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/sync-doc-links.aln --self-test); printf '%s\n' "$$out" | grep -Fqx "sync-doc-links self-test: ALL PASSED"
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/check_pre_push.aln --base "$$PRE_PUSH_BASE" --head HEAD

# Enable repo-managed pre-commit (staged hygiene) & pre-push (push hygiene checks) installed outside the
# working tree under `$(cd "$(git rev-parse --git-common-dir)" && pwd)/alien-trusted-hooks.d/v-*` along with the complete
# trusted toolchain (`alien-compiler`, `alien`, `alien-run`, `alien-fmt`, `alien-lean`) and an immutable bootstrap `lib/`+`tools/scripts/`.
# Snapshots are immutable once published and never pruned during install so concurrent installs, included configs, and
# in-flight hooks can never lose a live generation.
install-hooks: build/alien-compiler build/alien build/alien-run build/alien-fmt build/alien-lean
	@set -eu; \
	CDIR=$$(cd "$$(git rev-parse --git-common-dir)" && pwd); \
	VROOT="$$CDIR/alien-trusted-hooks.d"; \
	mkdir -p "$$VROOT"; \
	STAGE=$$(mktemp -d "$$VROOT/stage-XXXXXXXX"); \
	cleanup() { \
	  if [ -n "$$STAGE" ]; then rm -rf "$$STAGE"; STAGE=""; fi; \
	}; \
	on_sig() { cleanup; exit 130; }; \
	trap 'cleanup' EXIT; \
	trap 'on_sig' HUP INT TERM; \
	mkdir -p "$$STAGE/tools"; \
	cp -f .githooks/pre-commit "$$STAGE/pre-commit"; \
	cp -f .githooks/pre-push "$$STAGE/pre-push"; \
	cp -f build/alien-compiler "$$STAGE/alien-compiler"; \
	cp -f build/alien "$$STAGE/alien"; \
	cp -f build/alien-run "$$STAGE/alien-run"; \
	cp -f build/alien-fmt "$$STAGE/alien-fmt"; \
	cp -f build/alien-lean "$$STAGE/alien-lean"; \
	cp -R lib "$$STAGE/lib"; \
	cp -R tools/scripts "$$STAGE/tools/scripts"; \
	chmod +x "$$STAGE/pre-commit" "$$STAGE/pre-push" "$$STAGE/alien-compiler" "$$STAGE/alien" "$$STAGE/alien-run" "$$STAGE/alien-fmt" "$$STAGE/alien-lean"; \
	PATH="/usr/bin:/bin" "$$STAGE/alien-run" --lib-dir "$$STAGE/lib" "$$STAGE/tools/scripts/check_pre_push.aln" --self-test >/dev/null; \
	VDIR=$$(mktemp -d "$$VROOT/v-XXXXXXXX"); \
	rmdir "$$VDIR"; \
	mv "$$STAGE" "$$VDIR"; \
	STAGE=""; \
	if [ "$$(git config --bool --get extensions.worktreeConfig 2>/dev/null || echo false)" = "true" ]; then \
	  CFG_ARG="--worktree"; \
	  SCOPE=" (worktree config)"; \
	else \
	  CFG_ARG="--local"; \
	  SCOPE=""; \
	fi; \
	n=0; \
	until git config "$$CFG_ARG" core.hooksPath "$$VDIR" 2>/dev/null; do \
	  n=$$((n + 1)); \
	  if [ "$$n" -ge 40 ]; then git config "$$CFG_ARG" core.hooksPath "$$VDIR"; fi; \
	  sleep 0.05; \
	done; \
	EFF=$$(git config --includes --get core.hooksPath 2>/dev/null || true); \
	if [ "$$EFF" != "$$VDIR" ]; then \
	  echo "install-hooks: effective core.hooksPath ('$$EFF') does not match installed '$$VDIR'; check 'git config --show-origin --includes --get-all core.hooksPath'" >&2; \
	  exit 1; \
	fi; \
	echo "[OK] Installed & verified trusted hooks + full toolchain in $$VDIR$$SCOPE"

# Perf & compile-time guard v3.0 (tools/scripts/check_perf_guard.aln + tools/scripts/perf_guard/*.aln, budgets in
# bench/perf_guard/budgets.json): 32-core dynamic work queue, 4-counter PMU (instructions, cycles, branches,
# branch-misses), Cachegrind copy-volume guard, real Linux /proc/self RSS scenarios, multi-target format validation
# (ELF 4-bucket, Mach-O64, COFF/PE64, Wasm32, AMBC), 5 isolated single-codec tree-shaking guards, multi-pillar apps,
# developer-loop latency, and fail-closed budget-diff enforcement.
# RATCHET=1 tightens beaten budgets (never loosens); PERF_GUARD_ARGS passes extra flags (--cpus, --only, --json-out,
# --baseline, --no-perf, --allow-unbudgeted); PERF_GUARD_BASE sets base ref for check-perf-guard-diff.
PERF_GUARD_ARGS ?=
PERF_GUARD_BASE ?= origin/main
PERF_GUARD_RATCHET = $(if $(filter 1,$(RATCHET)),--ratchet)
PERF_GUARD_STRICT = $(if $(filter 1,$(RATCHET)),,--strict-profile)
check-perf-guard: build/alien-compiler build/alien build/alien-run build/alien-eval build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); st=$$(PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/check_perf_guard.aln --self-test 2>&1) || { printf '%s\n' "$$st"; exit 2; }; printf '%s\n' "$$st" | grep '^ *\[SKIP\]' || true; \
	PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/check_perf_guard.aln --full --heavy $(PERF_GUARD_STRICT) $(PERF_GUARD_RATCHET) $(PERF_GUARD_ARGS)

check-perf-guard-quick: build/alien-compiler build/alien build/alien-run build/alien-eval build/alien-ir-verify
	@set -eu; $(SCRIPT_CACHE_SH); st=$$(PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/check_perf_guard.aln --self-test 2>&1) || { printf '%s\n' "$$st"; exit 2; }; printf '%s\n' "$$st" | grep '^ *\[SKIP\]' || true; \
	PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/check_perf_guard.aln --quick $(PERF_GUARD_STRICT) $(PERF_GUARD_RATCHET) $(PERF_GUARD_ARGS)

check-perf-guard-diff: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/check_perf_guard.aln --check-budget-diff "$(PERF_GUARD_BASE)" $(PERF_GUARD_ARGS)

# Fail-closed coverage gate: every bench/<suite>/ directory must be bound in bench/perf_guard/coverage_manifest.sexp
# to a budgeted workload, recorded history, the stdlib rollup or a hardware profile that exists in the checked tree.
check-perf-guard-coverage: build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/check_perf_guard_coverage.aln --self-test

# Static CI budgets: job counts and the longest time limit of the CI workflows against bench/perf_guard/budgets.json.
# Takes under a second and needs only build/alien-run, no compiler run or network. Pass CI_PERF_ARGS=--allow-unbudgeted while a metric has no baseline.
CI_PERF_ARGS ?=
check-ci-perf: build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/check_ci_perf.aln $(CI_PERF_ARGS)

# Score a non-Pareto tradeoff between two Perf-Guard v2 reports (pass PERF_GUARD_ARGS="--tradeoff-base <base.json> --tradeoff-head <head.json> [--debt-json <debt.json>] [--scope general|single-target|narrow]")
score-tradeoff: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/check_perf_guard.aln --score-tradeoff $(PERF_GUARD_ARGS)

bisect-perf-guard: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/bisect_perf_guard.aln $(PERF_GUARD_ARGS)

# Regenerate all 16 managed benchmark outputs (12 SVG charts under docs/assets/charts/bench-*.svg plus README.md, docs/benchmarks.md, docs/concurrency-guide.md, and docs/ml.md; pure Alien, zero python3)
update-bench-docs: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tools/scripts/update-bench-docs.aln

# Append live working-tree HEAD benchmark snapshots idempotently to bench/history/*.jsonl (pure Alien, zero python3)
record-bench-history: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/history/bench_history.aln --record

# Evaluate latest bench/history/*.jsonl snapshots against immediate predecessors and all-time bests (pass BENCH_HISTORY_ARGS="--strict" to fail on open all-time-best drifts)
BENCH_HISTORY_ARGS ?=
check-bench-regressions: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tools/scripts/history/bench_history.aln --check $(BENCH_HISTORY_ARGS)

# Synchronize shifted #L<line> source deep links and verify doc links/anchors (pure Alien, zero python3)
sync-doc-links: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); out=$$(PATH="$(TOOL_PATH)" ./tools/scripts/sync-doc-links.aln --self-test); printf '%s\n' "$$out" | grep -Fqx "sync-doc-links self-test: ALL PASSED"
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tools/scripts/sync-doc-links.aln

# Verify the Alien-ML Lean 4 proofs bench/verify/ml/*.lean (arena/plan memory safety, lossless speculative decoding,
# Q8_0/Q4 quantization bounds, TP4 serving safety, RecSys, RecSys serving-kernel contracts with a fifteen-fault
# mutation gate, OCP MXFP/CDNA4, DCN launch and tensor shape contracts with per-claim refutations, and quantization
# layouts with an extraction freshness check and an eleven-fault source mutation suite) and
# bench/verify/serve_scale/*.lean (AlienServe-Scale TP
# sharding, staging slab, and collective protocol safety) through the m13 driver: one parallel batch (VERIFY_JOBS
# workers) compiles and audits each file exactly once with `run_verify.aln --verify-acr-file` (the verify-acr gate:
# static scan, then `lean -DwarningAsError=true` with a synthetic `#print axioms` per public theorem, standard axioms
# only, and the gate's audited count must equal the driver's own theorem count), alongside the gate's
# `--scan-lean-file` on each file and the R32 bypass regression (each fixture must fail that gate while plain lean
# compiles it silently). FAILS, exit 1, if lean is missing, like verify-acr: the proofs are the point of this target.
verify-ml: build/alien-compiler build/alien build/alien-run build/alien-lean
	@build/alien-run --lib-dir lib bench/verify/ml/check-quant-extraction.aln --check
	@set -eu; PATH="$(TOOL_PATH)"; \
	if [ -n "$(LEAN)" ]; then \
		[ -x "$(LEAN)" ] || { echo "ERROR: LEAN=$(LEAN) is not executable" >&2; exit 1; }; \
		set -- --lean "$(LEAN)"; \
	else \
		command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
		set --; \
	fi; \
	for req in ArenaPlanProofs QuantBoundProofs QuantProofs SpecDecodeProofs ServingSafetyProofs RecSysProofs RecSysServingKernelExtracted RecSysServingKernelProofs OcpMxfpCdna4Extracted OcpMxfpCdna4Proofs DcnLaunchExtracted DcnLaunchProofs DcnWideExtracted DcnWideProofs DlrmLaunchExtracted DlrmLaunchProofs FlashAttnLaunchExtracted FlashAttnLaunchProofs ShapeExtracted ShapeProofs PureAlnGpuProofs PureAlnGpuSm90aProofs; do \
		[ -f "bench/verify/ml/$$req.lean" ] || { echo "ERROR: missing bench/verify/ml/$$req.lean" >&2; exit 1; }; \
	done; \
	for req in bench/verify/serve_scale/TpShardArenaProofs.lean bench/verify/serve_scale/TpCollectiveProtocolProofs.lean; do \
		[ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; \
	done; \
	build/alien-run --lib-dir lib --build-only bench/verify/run_verify.aln >/dev/null; \
	build/alien-run --lib-dir lib bench/verify/ml/check-quant-extraction.aln --mutants "$$@"; \
	build/alien-run --lib-dir lib bench/verify/ml/check-recsys-serving-extraction.aln --check; \
	build/alien-run --lib-dir lib bench/verify/ml/check-ocp-mxfp-cdna4-extraction.aln --check; \
	build/alien-run --lib-dir lib bench/verify/ml/check-shape-extraction.aln --check; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --check-crypto-extraction DcnLaunchExtracted; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --check-crypto-extraction DcnWideExtracted; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --check-crypto-extraction DlrmLaunchExtracted; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --check-crypto-extraction FlashAttnLaunchExtracted; \
	build/alien-run --lib-dir lib tests/ml/core/m13_lean_ml_proofs_test.aln --require-lean --jobs "$(VERIFY_JOBS)" "$$@"; \
	build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/ml/check_recsys_serving_mutants.aln --jobs "$(VERIFY_JOBS)" "$$@"; \
	build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/ml/check_ocp_mxfp_cdna4_mutants.aln --jobs "$(VERIFY_JOBS)" "$$@"; \
	build/alien-run --lib-dir lib bench/verify/ml/check_shape_mutants.aln --jobs "$(VERIFY_JOBS)" "$$@"; \
	build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/ml/check_dcn_launch_mutants.aln "$$@"; \
	build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/ml/check_dcn_wide_mutants.aln "$$@"; \
	build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/ml/check_dlrm_launch_mutants.aln "$$@"; \
	build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/ml/check_flash_attn_launch_mutants.aln "$$@"; \
	build/alien-run --lib-dir lib tests/ml/gpu/pure_aln_gpu_bridge_test.aln --require-lean "$$@"
	@set -eu; PATH="$(TOOL_PATH)"; \
	LEAN=$(LEAN) build/alien-run --lib-dir lib tests/ml/pure_aln_gpu_sm90a_bridge_test.aln --require-lean

# Run Lean 4 formal verifiability benchmark (FAILS, exit 1, if lean is missing: the proof stages are the point of this target; pure Alien harness, zero python3)
# Note: verify-crypto already runs all 34 crypto Lean files plus 2 shared preludes + drift checks, so verify-crypto-lean is not repeated here,
# and verify-domains already runs every single-file domain gate (web-core, wave6, wave7, wave75, db, dw, browser, touch,
# contracts) in parallel. With UPDATE_BENCH_DOCS=0 (gate mode) run_verify extracts once and writes its JSON to a temp
# file, leaving the tracked bench/verify/verif_results.json and docs untouched; otherwise (benchmark mode) it reports
# the median of 5 extractions, rewrites verif_results.json and regenerates the benchmark docs itself.
TRAIN_CORE_LEAN_FILES := bench/verify/train_core/TrainPlannerExtracted.lean \
                         bench/verify/train_core/TrainPlannerProof.lean

# Check the training design theorems, then fresh planner extraction and host codec exactness.
verify-train: build/alien-compiler build/alien build/alien-run build/alien-ir-verify build/alien-lean \
              $(TRAIN_CORE_LEAN_FILES)
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-run --lib-dir lib --build-only bench/verify/run_verify.aln >/dev/null; \
	for f in bench/verify/train/TrainArenaProofs.lean bench/verify/train/TrainLoraGrpoProofs.lean bench/verify/train/diff_planner_check.lean; do \
	  build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file "$$f"; \
	done; \
	build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/train/verify_lean.aln
	PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib bench/verify/train_core/check_extracted.aln

# Verify AlienVLM Init-only Lean 4 arena, geometry/bijection/M-RoPE/allocator proofs,
# and live 3-way Lean <-> Pure-Alien <-> C11 conformance bridge (zero .sh scripts).
verify-vlm: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	build/alien-run --lib-dir lib --build-only bench/verify/run_verify.aln >/dev/null; \
	for f in bench/verify/vlm/VlmArenaProofs.lean bench/verify/vlm/VlmGeometryProofs.lean bench/verify/vlm/diff_planner_check.lean; do \
	  lean -DwarningAsError=true "$$f"; \
	  build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file "$$f"; \
	done; \
	build/alien-run --lib-dir ext/ml/vlm bench/verify/vlm/check_vlm_conformance.aln; \
	build/alien-run --lib-dir lib ext/ml/vlm/alien_vlm.aln; \
	tmp_bin=$$(mktemp "$${TMPDIR:-/tmp}/vlm_c11_plan.XXXXXX"); \
	tmp_obj=$$(mktemp "$${TMPDIR:-/tmp}/vlm_ffi.XXXXXX.o"); \
	tmp_arena=$$(mktemp "$${TMPDIR:-/tmp}/vlm_arena.XXXXXX.o"); \
	trap 'rm -f "$$tmp_bin" "$$tmp_obj" "$$tmp_arena"' EXIT; \
	./build/alien -O2 --verify-ir --file ext/ml/rt_aln/engines/engine_vlm_arena.als --out-obj "$$tmp_arena"; \
	if command -v "$(CC)" >/dev/null 2>&1; then \
	  $(CC) -std=c11 -Wall -Wextra -Werror -pedantic -Iext/ml/vlm bench/verify/vlm/check_c11_plan.c "$$tmp_arena" -o "$$tmp_bin"; \
	  "$$tmp_bin"; \
	else \
	  echo "[SKIP] verify-vlm C11 conformance: $(CC) not found"; \
	fi; \
	./build/alien --compiler ./build/alien-compiler --no-macro-cache --lib-dir lib --file ext/ml/vlm/vlm_ffi.aln --lib --out-obj "$$tmp_obj"; \
	if command -v nm >/dev/null 2>&1; then \
	  for sym in vlm_smart_resize vlm_query_device_caps vlm_engine_create vlm_engine_destroy vlm_engine_load_model_dir vlm_seq_alloc vlm_seq_free vlm_engine_encode_images vlm_engine_prefill vlm_engine_decode; do \
	    nm -u "$$tmp_obj" | grep -Eq "(^|[[:space:]])U[[:space:]]+_?$${sym}\$$"; \
	  done; \
	  echo "[OK] AlienVLM FFI ELF object compiled and all 10 C ABI imports verified"; \
	else \
	  echo "[SKIP] verify-vlm FFI import check: nm not found"; \
	fi; \
	build/alien-run --lib-dir lib bench/verify/vlm/run_vlm_host_gates.aln; \
	build/alien-run --lib-dir lib tests/ml/llm/m35_vlm_cuda_pure_aln_test.aln


# Verify AlienDW-GPU Init-only Lean 4 proofs, 3-way C11/Alien/Lean planner parity, and FFI ABI check.
verify-dw-gpu: build/alien-compiler build/alien build/alien-run build/alien-ir-verify
	@set -eu; PATH="$(TOOL_PATH)"; \
	for f in bench/verify/dw_gpu/DwArenaProofs.lean bench/verify/dw_gpu/DwRelSemanticsProofs.lean bench/verify/dw_gpu/DwRadixBoundsProofs.lean bench/verify/dw_gpu/DwHashJoinProofs.lean bench/verify/dw_gpu/DwPqQuantProofs.lean bench/verify/dw_gpu/diff_planner_check.lean; do \
	  test -f "$$f"; \
	done; \
	$(MAKE) --no-print-directory -C ext/ml/dw_gpu all

# Verify shared typed Lean 4 support library (AlienTypedPrelude.lean) and proof-only tactic pack (AlienSimp.lean).
verify-typed-support: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/AlienTypedPrelude.lean; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --verify-acr-file bench/verify/AlienSimp.lean; \
	build/alien-run --lib-dir lib tests/lean_typed/prelude_simp_test.aln

TYPED_PILOT_LEAN_FILES := bench/verify/typed_pilot/F32MathTypedExtracted.lean bench/verify/typed_pilot/ZstdFseTypedExtracted.lean bench/verify/typed_pilot/AlienDbTypedExtracted.lean bench/verify/typed_pilot/F32MathTypedPilot.lean bench/verify/typed_pilot/ZstdFseTypedPilot.lean bench/verify/typed_pilot/AlienDbTypedPilot.lean

# Verify Wave 3 --typed extraction pilot suites (zero-drift extraction, top-level M parity, Lean 4.36.0 proofs, and clean-scope _ParityCheck).
verify-typed-pilot: build/alien-compiler build/alien build/alien-lean build/alien-run
	@set -eu; PATH="$(TOOL_PATH)"; \
	for req in $(TYPED_PILOT_LEAN_FILES); do [ -f "$$req" ] || { echo "ERROR: missing $$req" >&2; exit 1; }; done; \
	build/alien-run --lib-dir lib bench/verify/typed_pilot/check-typed-pilot-extraction.aln --check; \
	build/alien-run --lib-dir lib bench/verify/typed_pilot/check-typed-pilot-parity.aln --verify-all --jobs "$(VERIFY_JOBS)"; \
	build/alien-run --lib-dir lib --lib-dir bench/verify bench/verify/typed_pilot/check-typed-pilot-mutants.aln --jobs "$(VERIFY_JOBS)"

.PHONY: audit-proof-value
audit-proof-value: build/alien-compiler build/alien build/alien-run
	@build/alien-run --lib-dir lib bench/verify/audit_proof_value.aln

# Check pinned manifests and the frozen proof-line coverage baseline, allowing additional proof lines.
.PHONY: check-lean-pins
check-lean-pins: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib bench/verify/check-lean-pins.aln --self-test
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib bench/verify/check-lean-pins.aln --all --require-lean

# Check the working tree as well as the committed range. CI sets PRE_PUSH_BASE to the event base.
verify-provenance: build/alien-compiler build/alien build/alien-run build/alien-fmt
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	build/alien-run --lib-dir lib bench/verify/audit_proof_value.aln; \
	build/alien-run --lib-dir lib bench/verify/check-lean-pins.aln --all --require-lean; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --provenance-audit; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --provenance-ratchet "$$PRE_PUSH_BASE" --head HEAD; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --provenance-ratchet HEAD; \
	build/alien-run --lib-dir lib bench/verify/run_verify.aln --statement-links unverified; \
	build/alien-run --lib-dir lib bench/verify/audit_proof_value.aln --self-test; \
	build/alien-run --lib-dir lib tests/lean_provenance_test.aln

# Standalone Workload 5 runner invoked by both `make verify` and sharded CI (single source of truth).
run-verify-core: build/alien-compiler build/alien build/alien-lean build/alien-opt build/alien-ir-verify build/alien-run build/alien-runner
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./bench/verify/run-mutants.aln --self-test
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-runner deps
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/tooling/verification_workload_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" VERIFY_JOBS="$(VERIFY_JOBS)" UPDATE_BENCH_DOCS="$${UPDATE_BENCH_DOCS:-1}" ./bench/verify/run_verify.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" VERIFY_JOBS="$(VERIFY_JOBS)" build/alien-run --lib-dir lib --lib-dir bench/verify tests/tooling/core_diff_test.aln

verify: all verify-acr verify-tv verify-ml verify-moe verify-crypto verify-mvc verify-domains verify-core-bind verify-browser-render verify-zstd verify-codec verify-f32-math verify-swiss-map verify-wire-checked verify-dns-checked verify-ws-checked verify-asn1-checked verify-quic-checked verify-tls13-checked verify-http2-checked verify-cbor-checked verify-proto-checked verify-msgpack-checked verify-jwt-checked verify-http1-checked verify-uri-checked verify-pem-checked verify-x509-checked verify-cose-checked verify-multipart-checked verify-ssh-checked verify-elf-checked verify-png-checked verify-tar-checked verify-zip-checked verify-gzip-checked verify-xaoa-checked verify-gif-checked verify-wav-checked verify-bmp-checked verify-webp-checked verify-zstd-checked verify-lz4-checked verify-flac-checked verify-jpeg-checked verify-bzip2-checked verify-xz-checked verify-ttf-checked verify-pe-checked verify-snappy-checked verify-macho-checked verify-sqlite-checked verify-ogg-checked verify-mp4-checked verify-pcap-checked verify-net-pkt-checked verify-rtp-rtcp-checked verify-pgwire-checked verify-brotli-checked verify-tiff-checked verify-mqtt-checked verify-parquet-checked verify-ebml-checked verify-pdf-checked verify-resp-checked verify-arrow-ipc-checked verify-mysql-checked verify-tv-x86 verify-tv-validators verify-fsm verify-os verify-os-extract verify-os-unified-extract verify-alien-s-extract verify-os-capstone verify-alienfs verify-aliennet verify-alienboot verify-alienhal verify-os-ui verify-interlock verify-audio-rt verify-game verify-ml-mobile verify-diffusion verify-os-whole-access verify-alienvault verify-otel verify-train verify-vlm verify-dw-gpu verify-typed-support verify-typed-pilot verify-db-mutants verify-db-mobile-mutants verify-media-mutants verify-game-mutants verify-touch-mutants verify-touch-kit-mutants verify-provenance
	@$(MAKE) --no-print-directory run-verify-core UPDATE_BENCH_DOCS="$${UPDATE_BENCH_DOCS:-1}" VERIFY_JOBS="$(VERIFY_JOBS)"

# Run 7-language head-to-head benchmark (Alien vs Python vs Node.js vs C vs Rust vs Go vs Erlang)
# bench/run_bench.aln gates update-bench-docs on full 7-language runs and honors UPDATE_BENCH_DOCS=0.
bench: all
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-runner deps
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./bench/run_bench.aln

# Build and run all pure-Lisp showcase examples and beginner tutorial lessons (checks tutorial views before any render)
examples: build/alien-compiler tools
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/tooling/tutorial_examples_test.aln
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-runner examples

# Run all 7 beginner tutorial lessons, --caps none isolation, --verify-native, and byte-exact rendered view checks
test-tutorial: build/alien-compiler build/alien build/alien-run build/alien-render build/alien-verify
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/tooling/tutorial_examples_test.aln

# Cold first-time Stage-0 bootstrap on a fresh Linux x86-64 host. EXCEPTION to the kernel-only rule for the compiler: it needs a C11
# compiler ($(CC)) + libm once to build tools/bootstrap/stage0_vm.c; after Stage-1 no gcc/as/ld/libc/Python is ever used.
ifdef DARWIN_HOST
# Cold bootstrap on macOS Apple Silicon: build/alien-bootstrap is a native arm64 Mach-O Stage-1 compiler, linked by
# clang from BOOTSTRAP_OBJ (a Mach-O object cross-built elsewhere, e.g. on Linux with
# `build/alien-compiler --call xa-compile-air-obj-cli -- --target aarch64-apple-darwin -O2 --aln-manifest <m> --out-obj
# stage1_macos.o`, where <m> lists build/xa_compiler_all.aln and tools/cli/xa_compiler_main.aln) or, without it, compiled
# by the C Stage-0 VM (tools/bootstrap/stage0_vm.c built with Apple clang); `make compiler` then self-hosts it to the
# Mach-O fixed point. That uncached build still stores its verified compiler, so a later `make compiler` is a cache hit.
BOOTSTRAP_OBJ ?=
bootstrap: build build/xa_compiler_all.aln $(COMPILER_MAIN)
	@set -eu; s0d=$$(mktemp -d build/.stage0.XXXXXX); \
	trap 'rm -rf -- "$$s0d"' EXIT; trap 'exit 1' HUP INT TERM; \
	if [ -n "$(BOOTSTRAP_OBJ)" ]; then \
		echo "[bootstrap] linking $(BOOTSTRAP_OBJ) into build/alien-bootstrap"; \
		cp -- "$(BOOTSTRAP_OBJ)" "$$s0d/stage1.o"; \
	else \
		$(CC) -O3 -std=c11 -Wall -Wextra -o "$$s0d/stage0_vm" tools/bootstrap/stage0_vm.c -lm; \
		echo "[Stage-0] compiling build/xa_compiler_all.aln + $(COMPILER_MAIN) to an arm64 Mach-O object in the C VM..."; \
		ALIEN_STAGE0_JOBS="$${ALIEN_STAGE0_JOBS:-auto}" "$$s0d/stage0_vm" build/xa_compiler_all.aln "(xa-compile-air-obj-opts (xa-obj-read-forms-loop (list \"build/xa_compiler_all.aln\" \"$(COMPILER_MAIN)\") nil) \"aarch64-apple-darwin\" \"$$s0d/stage1.o\" nil \"\" nil nil \"$(MACOS_MINOS)\" nil \"all\" t $(if $(filter -O2,$(DARWIN_COMPILER_OPT)),t,nil) nil nil 4194304)" > /dev/null; \
	fi; \
	$(DARWIN_LINK) "$$s0d/stage1.o" -o build/alien-bootstrap $(DARWIN_LDFLAGS); \
	echo "[OK] build/alien-bootstrap ($$(wc -c < build/alien-bootstrap | tr -d ' ') B)"; \
	rm -f build/alien-compiler
	$(MAKE) NO_CACHE=1 COMPILER_CACHE_SEED=1 BOOTSTRAP_BIN=build/alien-bootstrap build/alien-compiler
	$(MAKE) NO_CACHE=1 COMPILER=build/alien-compiler tools
else
bootstrap: build build/xa_compiler_all.aln
	@set -eu; s0d=$$(mktemp -d build/.stage0.XXXXXX); \
	trap 'rm -rf -- "$$s0d"' EXIT; trap 'exit 1' HUP INT TERM; \
	PATH="$$HOME/.local/bin:$$PATH" $(CC) -O3 -std=c11 -Wall -Wextra -o "$$s0d/stage0_vm" tools/bootstrap/stage0_vm.c -lm; \
	"$$s0d/stage0_vm" --bootstrap build/xa_compiler_all.aln build/alien-compiler
	$(MAKE) NO_CACHE=1 COMPILER=build/alien-compiler tools
endif

# Build stage0_vm into a private temp dir and run the Stage-0 programs on it. This needs only a C compiler, so it works in a
# fresh checkout before `make bootstrap` (prints [SKIP] without one). `make test` runs the same programs with the same rules
# through tests/stage0/run_stage0_tests.aln. An empty STAGE0_PROGRAMS, a missing or blank expectation and an unmatched
# wildcard all fail, so the target never passes without a comparison. stage0_selftest_*.aln belong to stage0_vm --self-test.
STAGE0_PROGRAMS ?= $(filter-out tests/stage0/stage0_selftest_%,$(wildcard tests/stage0/stage0_*.aln))
stage0-smoke:
	@set -eu; PATH="$$HOME/.local/bin:$$PATH"; \
	[ -n "$(strip $(STAGE0_PROGRAMS))" ] || { echo "[FAIL] stage0-smoke: no programs matched" >&2; exit 1; }; \
	command -v $(firstword $(CC)) >/dev/null 2>&1 || { echo "[SKIP] stage0-smoke: $(firstword $(CC)) not found"; exit 0; }; \
	d=$$(mktemp -d "$${TMPDIR:-/tmp}/alien-stage0-smoke.XXXXXX"); trap 'rm -rf -- "$$d"' EXIT; trap 'exit 1' HUP INT TERM; \
	$(CC) -O3 -std=c11 -Wall -Wextra -Werror -o "$$d/vm" tools/bootstrap/stage0_vm.c -lm; \
	bad=0; for f in $(STAGE0_PROGRAMS); do \
		rc=0; "$$d/vm" "$$f" '(main)' > "$$d/got" 2> "$$d/err" || rc=$$?; \
		case "$${f##*/}" in \
		*_reject_*) sed -n 's/^;; Expected error: //p' "$$f" | head -n 1 > "$$d/want"; \
			[ "$$rc" -gt 0 ] && [ "$$rc" -lt 124 ] && cat "$$d/got" "$$d/err" | grep -qF -- "$$(cat "$$d/want")" || rc=fail;; \
		*) if [ -f "$${f%.aln}.expected" ]; then cat -- "$${f%.aln}.expected"; else printf '%s\n' "$$(sed -n 's/^;; Expected output: //p' "$$f" | head -n 1)"; fi > "$$d/want"; \
			[ "$$rc" = 0 ] && cmp -s "$$d/want" "$$d/got" || rc=fail;; \
		esac; \
		grep -q '[^[:space:]]' "$$d/want" || { rc=fail; echo "no expectation in $$f"; }; \
		if [ "$$rc" != fail ]; then echo "[PASS] stage0-smoke: $$f"; continue; fi; \
		bad=1; echo "[FAIL] stage0-smoke: $$f"; echo "want:"; cat "$$d/want"; echo "got:"; cat "$$d/got" "$$d/err"; \
	done; exit "$$bad"

# Full Stage-1 == Stage-2 == Stage-3 byte-for-byte cold-bootstrap verification on Linux x86-64.
stage0-verify: build/xa_compiler_all.aln
	@set -eu; \
	if [ "$$(uname -s)" != "Linux" ] || [ "$$(uname -m)" != "x86_64" ]; then \
		echo "[SKIP] stage0-verify: Linux x86_64 ELF Stage-1==Stage-2==Stage-3 check only"; \
		exit 0; \
	fi; \
	s0d=$$(mktemp -d "$${TMPDIR:-/tmp}/alien-stage0-verify.XXXXXX"); \
	trap 'rm -rf -- "$$s0d"' EXIT; trap 'exit 1' HUP INT TERM; \
	PATH="$$HOME/.local/bin:$$PATH" $(CC) -O3 -std=c11 -Wall -Wextra -Werror -o "$$s0d/stage0_vm" tools/bootstrap/stage0_vm.c -lm; \
	"$$s0d/stage0_vm" --verify-stage1 --bootstrap build/xa_compiler_all.aln "$$s0d/alien-compiler"

# Let the compiler repeat Stage-2 and Stage-3 of the warm build and require the bytes of build/alien-compiler each time. The
# bootstrap job in CI may accept its seed after one compile, so the cold bootstrap job runs this to catch output that changes
# between runs or that depends on the paths of the warm build. The compile sees its source, its command line and its
# environment, so the names, and the variables that make would add, must stay as in the step of that job. What still differs,
# and so stays unchecked: s1 is a copy of the compiler and not the output of a seed, the random part of the directory name, and
# the environment that GitHub gives each job, with the REF_TYPE of that step.
.PHONY: compiler-repeat-check
compiler-repeat-check:
	@set -eu; \
	if [ "$$(uname -s)-$$(uname -m)" != Linux-x86_64 ]; then echo "[SKIP] compiler-repeat-check: needs Linux x86-64"; exit 0; fi; \
	[ -x build/alien-compiler ] && [ -f build/xa_compiler_all.aln ] || { echo "compiler-repeat-check: build the compiler first" >&2; exit 1; }; \
	unset MAKEFLAGS MFLAGS MAKELEVEL ALIEN_DERIVED_CACHE DERIVED_CACHE_DIR PRE_PUSH_BASE; \
	WDIR=$$(mktemp -d build/.warm.XXXXXX); trap 'rm -rf -- "$$WDIR"' EXIT; trap 'exit 1' HUP INT TERM; \
	cp build/alien-compiler "$$WDIR/s1"; \
	for i in 1 2; do \
		out="$$WDIR/s$$((i + 1))"; \
		"$$WDIR/s$$i" --call xa-compile-air-m4b-elf-packed --aln-file-arg build/xa_compiler_all.aln --out-elf "$$out" -- --compiler-host; \
		chmod +x "$$out"; \
		cmp build/alien-compiler "$$out"; \
	done; \
	echo "[PASS] compiler-repeat-check: Stage-2 and Stage-3 of the warm build gave the same bytes"

# Check or install optional dev/test/verify/bench host dependencies (supports rootless ~/.local)
check-deps:
	./tools/scripts/setup-deps.sh --check

setup-deps:
	./tools/scripts/setup-deps.sh

# Register the zero-conflict merge driver for the generated files .gitattributes marks merge=alien-derived
# (src/air/rt/x64_tmpl/xa_air_rt_x64_tmpl*.aln, docs/rendered/*/**). Idempotent, local to this checkout.
setup-git-merge:
	@set -eu; \
	command -v git >/dev/null 2>&1 || { echo "[setup-git-merge] git not found in PATH" >&2; exit 1; }; \
	git rev-parse --git-dir >/dev/null 2>&1 || { echo "[setup-git-merge] not inside a git checkout" >&2; exit 1; }; \
	[ -x tools/scripts/git-merge-derived.sh ] || { echo "[setup-git-merge] tools/scripts/git-merge-derived.sh is missing or not executable" >&2; exit 1; }; \
	git config --local merge.alien-derived.driver 'if [ -x ./tools/scripts/git-merge-derived.sh ]; then ./tools/scripts/git-merge-derived.sh %O %A %B %P; else git merge-file -L ours -L base -L theirs %A %O %B; fi'; \
	git config --local merge.alien-derived.name "Alien generated/derived file resolver (regenerate after merging)"; \
	echo "[setup-git-merge] merge.alien-derived installed in $$(git rev-parse --git-common-dir)/config"; \
	echo "[setup-git-merge] generated files now merge without conflict markers; rerun the regen target the driver names"

clean:
	rm -rf build .xao_cache $(ML_PTXZ_DIR)

# Delete BUILD_CACHE_DIR, XAO_CACHE_DIR and the derived cache. Each one must be a plain directory carrying the
# .alien-cache-marker the Makefile drops. A cache path that is itself a symlink is refused, so its target is never
# deleted; a symlinked parent directory (such as ~/.cache) is fine, as it is for alien-link. "/", $HOME, the working
# tree and any directory containing it are refused after resolving symlinks. The quoted case pattern compares the
# resolved paths literally (no glob or backslash-escape processing).
clean-cache:
	@set -u; $(CACHE_PORTABLE_SH); macros=; runs=; \
	if derived=$$(_rp_m "$$DERIVED_CACHE_DIR" 2>/dev/null) && [ "$$derived" != / ]; then macros="$$derived/macros"; runs="$$derived/run"; fi; \
	cur=$$(pwd -P) || exit 1; home=; tmpdir=; \
	if [ -n "$${HOME:-}" ] && [ -d "$$HOME" ]; then home=$$(CDPATH= cd -P -- "$$HOME" && pwd -P) || exit 1; fi; \
	if [ -n "$${TMPDIR:-}" ] && [ -d "$$TMPDIR" ]; then tmpdir=$$(CDPATH= cd -P -- "$$TMPDIR" && pwd -P) || exit 1; fi; \
	for raw in "$$macros" "$$runs" "$${BUILD_CACHE_DIR-.build_cache}" "$${XAO_CACHE_DIR-$$HOME/.cache/alien-xao}" "$$DERIVED_CACHE_DIR"; do \
		[ -n "$$raw" ] || continue; \
		while [ "$$raw" != "/" ] && [ "$$raw" != "$${raw%/}" ]; do raw="$${raw%/}"; done; \
		if [ -L "$$raw" ]; then echo "[clean-cache] refusing '$$raw': it is a symlink, not a plain directory" >&2; continue; fi; \
		[ -e "$$raw" ] || continue; \
		if [ ! -d "$$raw" ]; then echo "[clean-cache] refusing '$$raw': not a plain directory" >&2; continue; fi; \
		case "$$raw" in /*) abs="$$raw";; *) abs="$$cur/$$raw";; esac; \
		d=$$(CDPATH= cd -P "$$abs" && pwd -P) || continue; \
		case "$$cur/" in "$$d"/*) echo "[clean-cache] refusing '$$raw': it contains the working tree" >&2; continue;; esac; \
		if [ "$$d" = "/" ] || [ "$$d" = "/tmp" ] || [ "$$d" = "/var/tmp" ] || [ "$$d" = "/private/tmp" ] || [ "$$d" = "/private/var/tmp" ] || [ "$$d" = "/dev/shm" ] || [ "$$d" = "/run/shm" ] || [ "$$d" = "$$home" ] || { [ -n "$$tmpdir" ] && [ "$$d" = "$$tmpdir" ]; } || [ "$$d" = "$$cur" ]; then echo "[clean-cache] refusing unsafe cache dir '$$raw'" >&2; continue; fi; \
		if [ -f "$$raw/.alien-cache-marker" ] && [ ! -L "$$raw/.alien-cache-marker" ]; then \
			if rm -rf -- "$$raw" && [ ! -e "$$raw" ]; then echo "[clean-cache] removed $$raw"; else echo "[clean-cache] failed to remove '$$raw'" >&2; fi; \
		else echo "[clean-cache] refusing '$$raw': no .alien-cache-marker; remove it manually if it is really a cache" >&2; fi; \
	done

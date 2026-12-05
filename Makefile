# (\ /) Alien -- Agent Language: Immutable, Effect-safe, Native
# Day-to-day toolchain (compile, link, test, fmt, render, eval, native verifier, script runner): zero gcc, zero as/ld,
# zero libc, zero Python. Two stated exceptions: the one-time cold `make bootstrap` needs a C11 compiler + libm, and
# `make verify` needs lean (it fails closed without it; zero python3).

CC ?= cc
COMPILER ?= build/alien-compiler
# Host detection: Linux x86-64 is the default build; a macOS Apple Silicon host (Darwin + arm64) builds native arm64
# Mach-O executables instead (the `ifdef DARWIN_HOST` recipes below; docs/MULTI-TARGET.md#native-macos-apple-silicon-host-build).
HOST_OS := $(shell uname -s 2>/dev/null || echo unknown)
HOST_ARCH := $(shell uname -m 2>/dev/null || echo unknown)
ifeq ($(HOST_OS)-$(HOST_ARCH),Darwin-arm64)
DARWIN_HOST := 1
# The cold bootstrap writes build/alien-bootstrap; later builds self-host from build/alien-compiler.
BOOTSTRAP_BIN ?= $(if $(wildcard build/alien-compiler),build/alien-compiler,build/alien-bootstrap)
# The build/XAO/derived caches rely on GNU stat/realpath/sha256sum; macOS builds always run uncached.
NO_CACHE ?= 1
# Rendered source views are derived docs; refresh them on Linux (make render-src still works on demand).
NO_RENDER ?= 1
MACOS_MINOS ?= 14.0
DARWIN_CC ?= $(CC)
DARWIN_LDFLAGS ?= -lpthread -lm
DARWIN_COMPILER_OPT ?= -O2
DARWIN_TOOL_OPT ?= -O1
DARWIN_LINK = "$(DARWIN_CC)" -arch arm64 -mmacosx-version-min=$(MACOS_MINOS)
DARWIN_OBJ_CLI = --call xa-compile-air-obj-cli -- --target aarch64-apple-darwin --minos $(MACOS_MINOS)
# tools/cli/xa_compiler_main.aln gives the object-built compiler the `--call <fn>` dispatcher of the Linux ELF runtime.
COMPILER_MAIN := tools/cli/xa_compiler_main.aln
TIMEOUT_120 := $(shell command -v timeout >/dev/null 2>&1 && echo 'timeout 120')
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
else ifneq ($(strip $(GIT_COMMON_DIR)),)
DERIVED_CACHE_DIR ?= $(GIT_COMMON_DIR)/alien-derived-cache
else
DERIVED_CACHE_DIR ?= $(BUILD_CACHE_DIR)/derived
endif
export DERIVED_CACHE_DIR
# abspath splits words, so prefix rather than normalize when the directory contains spaces.
override export ALIEN_DERIVED_CACHE := $(if $(findstring $(space),$(DERIVED_CACHE_DIR)),$(if $(filter /%,$(firstword $(DERIVED_CACHE_DIR))),,$(CURDIR)/)$(DERIVED_CACHE_DIR),$(abspath $(DERIVED_CACHE_DIR)))
ifneq ($(NO_CACHE),0)
override export ALIEN_NO_MACRO_CACHE := 1
endif
ifeq ($(ALIEN_SCRIPT_NO_CACHE),1)
override export ALIEN_NO_MACRO_CACHE := 1
endif
TMPL_SHARDS := $(addprefix src/xa_air_rt_x64_tmpl_,core.aln num.aln data.aln sys.aln sb.aln par.aln pal.aln)
TMPL_GEN_SRCS := tests/run_air_m4b_gen_templates.aln tests/air_m4b_gen_templates.aln \
	lib/exp/str.aln lib/exp/cli.aln lib/exp/sh.aln lib/exp/testkit.aln
COMPILER_MODULES := $(addprefix src/xa_,ir_asm.aln obj_elf.aln obj_macho.aln obj_coff.aln obj_wasm.aln stdlib.aln stdlib_embed.aln air.aln air_lower.aln ffi_abi.aln air_rt.aln air_rt_pal.aln air_rt_pal_win.aln air_rt_w1_num.aln air_rt_w1_data.aln air_rt_w1_sys.aln air_rt_w2_sb.aln air_rt_w2_par.aln air_rt_x64_tmpl.aln air_rt_x64_tmpl_core.aln air_rt_x64_tmpl_num.aln air_rt_x64_tmpl_data.aln air_rt_x64_tmpl_sys.aln air_rt_x64_tmpl_sb.aln air_rt_x64_tmpl_par.aln air_rt_x64_tmpl_pal.aln air_opt.aln air_ra.aln be_x64.aln be_a64.aln be_wasm.aln comp_mac.aln comp_traits.aln comp_types.aln comp_o2.aln comp_caps.aln comp_mod.aln acr_driver.aln acr_x64_switch.aln acr_a64_switch.aln acr_links.aln acr_runtime.aln acr_dirty_io.aln acr_reactor.aln acr_par.aln acr_pass.aln acr_compile.aln acr_compile_a64.aln)
TMPL_NON_SHARD_MODULES := $(filter-out $(TMPL_SHARDS),$(COMPILER_MODULES))
# alien-render source shards, in concatenation order: shared core, the four curly/indent targets, then one module per
# standalone backend, the self-test suite and finally the tools/xa_render.aln CLI driver.
RENDER_MODULES := $(addprefix tools/render/xa_render_,core.aln py_js_ts_rust_expr.aln py_js_ts_rust_forms.aln compact.aln go.aln erl.aln cpp.aln selftest.aln) tools/xa_render.aln
# alien-air-eval source shards, in concatenation order: values/arithmetic core, memory + parser + runtime helpers,
# runtime-call/SIMD evaluation, instruction dispatch and step loop, the self-test suite, then the tools/xa_air_eval.aln
# CLI driver.
AIR_EVAL_MODULES := $(addprefix tools/air_eval/xa_air_eval_,core.aln mem.aln exec.aln builtins.aln selftest.aln) tools/xa_air_eval.aln
# alien-lean source shards: T9C soundness extensions concatenated before tools/xa_lean.aln.
LEAN_MODULES := $(addprefix tools/lean/xa_lean_,t9c_ext.aln) tools/xa_lean.aln
# alien-verify source shards: T9C pre-substitution raw audit helpers concatenated before tools/xa_verify.aln.
VERIFY_MODULES := $(addprefix tools/verify/xa_verify_,t9c_raw.aln) tools/xa_verify.aln

# Shell helpers for the build/XAO caches (expanded at the top of each cache recipe).
#  cache_mark DIR FRESH: atomically drop the ownership marker .alien-cache-marker (mode 600 whatever the caller's umask,
#     so alien-link accepts the cache dir) that `make clean-cache` requires, only when the Makefile just created DIR
#     (FRESH=1) or DIR is empty / holds nothing but cache-shaped entries.
#  cache_store SRC DEST: atomically publish DEST.sha256 BEFORE DEST (mode 755) so concurrent `make -j` readers never see
#     an entry without its verified sidecar.
#  cache_fetch ENTRY DEST TMPL: copy ENTRY out of the cache only if its content matches ENTRY.sha256.
#  comp_sha COMPILER CACHE_DIR: compute sha256 of COMPILER once per (dev,inode,size,ns-mtime,ns-ctime) across `make -j`.
CACHE_SH = cache_mark() { _d="$$1"; [ -f "$$_d/.alien-cache-marker" ] && return 0; if [ "$$2" != 1 ]; then for _e in "$$_d"/* "$$_d"/.[!.]*; do [ -e "$$_e" ] || continue; case "$${_e\#\#*/}" in compiler-*|tool-*|render-stamps|scripts|derived|.comp-sha*|.tmp.*) ;; *) return 0;; esac; done; fi; _mt=$$(mktemp "$$_d/.tmp.mark.XXXXXX") || return 0; if ( umask 077; printf 'alien cache directory created by the Makefile; make clean-cache may delete it\n' > "$$_mt" ) && chmod 600 -- "$$_mt" && mv -f -- "$$_mt" "$$_d/.alien-cache-marker"; then _mt=""; else rm -f -- "$$_mt"; _mt=""; fi; return 0; }; \
cache_store() { ctmp=$$(mktemp "$$cache_dir/.tmp.XXXXXX") || return 1; stmp=$$(mktemp "$$cache_dir/.tmp.XXXXXX") || { rm -f -- "$$ctmp"; ctmp=""; return 1; }; if cp -p -- "$$1" "$$ctmp" && chmod 755 -- "$$ctmp" && sha256sum -- "$$ctmp" | cut -d' ' -f1 > "$$stmp" && mv -f -- "$$stmp" "$$2.sha256"; then stmp=""; if mv -f -- "$$ctmp" "$$2"; then ctmp=""; return 0; fi; rm -f -- "$$2.sha256"; fi; [ -z "$$ctmp" ] || rm -f -- "$$ctmp"; [ -z "$$stmp" ] || rm -f -- "$$stmp"; ctmp=""; stmp=""; return 1; }; \
cache_fetch() { tmp=$$(mktemp "$$3"); if cp -P -- "$$1" "$$tmp" 2>/dev/null && [ -f "$$1.sha256" ] && [ ! -L "$$1.sha256" ] && [ "$$(cat -- "$$1.sha256" 2>/dev/null)" = "$$(sha256sum -- "$$tmp" | cut -d' ' -f1)" ] && chmod 755 -- "$$tmp" && mv -f -- "$$tmp" "$$2"; then tmp=""; return 0; fi; rm -f -- "$$tmp"; tmp=""; echo "[CACHE] entry $$1 failed its sha256 check (missing/corrupt sidecar); rebuilding" >&2; return 1; }; \
comp_sha() { _cid=$$(stat -Lc '%d.%i.%s.%y.%z' -- "$$1" 2>/dev/null | tr ' :+/' '____'); _cf="$$2/.comp-sha.$$_cid"; if [ -n "$$_cid" ] && [ -f "$$_cf" ] && [ ! -L "$$_cf" ]; then _cs=$$(cat -- "$$_cf" 2>/dev/null || true); case "$$_cs" in *[!0-9a-f]*) ;; *) if [ "$${\#_cs}" = 64 ]; then printf '%s' "$$_cs"; return 0; fi ;; esac; fi; _cs=$$(sha256sum -- "$$1" | cut -d' ' -f1); if [ -n "$$_cid" ]; then _ct=$$(mktemp "$$2/.tmp.cs.XXXXXX" 2>/dev/null || true); if [ -n "$$_ct" ]; then if printf '%s\n' "$$_cs" > "$$_ct" && chmod 600 -- "$$_ct" && mv -f -- "$$_ct" "$$_cf" 2>/dev/null; then _ct=""; else rm -f -- "$$_ct"; _ct=""; fi; fi; fi; printf '%s' "$$_cs"; }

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
DERIVED_SH = derived_dir() { _dc="$${DERIVED_CACHE_DIR:-}"; \
	if [ "$(NO_CACHE)" != 0 ] || [ "$${ALIEN_NO_DERIVED_CACHE:-0}" = 1 ] || [ "$${ALIEN_SCRIPT_NO_CACHE:-0}" = 1 ]; then return 0; fi; \
	while [ -n "$$_dc" ] && [ "$$_dc" != / ] && [ "$$_dc" != "$${_dc%/}" ]; do _dc="$${_dc%/}"; done; \
	{ [ -n "$$_dc" ] && [ "$$_dc" != / ] && [ ! -L "$$_dc" ]; } || return 0; \
	case "$$_dc" in \
		/*) [ "$$(realpath -m -- "$$_dc" 2>/dev/null)" = "$$_dc" ] || return 0 ;; \
		*) _rel="$${_dc\#./}"; case "$$_rel" in ""|.|..|*/..|../*|*/../*) return 0 ;; esac; \
		   _cp=$$(pwd -P 2>/dev/null) || return 0; \
		   [ "$$(realpath -m -- "$$_dc" 2>/dev/null)" = "$$_cp/$$_rel" ] || return 0 ;; \
	esac; \
	_fresh=0; [ -e "$$_dc" ] || _fresh=1; \
	( umask 077; mkdir -p -- "$$_dc/$$1" ) 2>/dev/null || return 0; \
	{ [ -d "$$_dc" ] && [ ! -L "$$_dc" ] && [ -d "$$_dc/$$1" ] && [ ! -L "$$_dc/$$1" ]; } || return 0; \
	{ [ "$$(stat -c '%u:%a' -- "$$_dc" 2>/dev/null)" = "$$(id -u):700" ] && [ "$$(stat -c %u -- "$$_dc/$$1" 2>/dev/null)" = "$$(id -u)" ]; } || { chmod 700 -- "$$_dc" "$$_dc/$$1" 2>/dev/null || return 0; }; \
	[ "$$(stat -c '%u:%a' -- "$$_dc" 2>/dev/null)" = "$$(id -u):700" ] || return 0; \
	derived_mark "$$_dc" "$$_fresh"; \
	printf '%s' "$$_dc/$$1"; }; \
derived_mark() { { [ -e "$$1/.alien-cache-marker" ] || [ -L "$$1/.alien-cache-marker" ]; } && return 0; \
	if [ "$$2" != 1 ]; then \
		for _e in "$$1"/* "$$1"/.[!.]*; do [ -e "$$_e" ] || [ -L "$$_e" ] || continue; \
			case "$${_e\#\#*/}" in assemble|templates|render|doclinks|.tmp.*) ;; macros) [ ! -L "$$_e" ] && [ -f "$$_e/.alien-cache-marker" ] && [ ! -L "$$_e/.alien-cache-marker" ] || return 0 ;; *) return 0;; esac; \
		done; \
	fi; \
	_mt=$$(mktemp "$$1/.tmp.mark.XXXXXX" 2>/dev/null) || return 0; \
	if ( umask 077; printf 'alien cache directory created by the Makefile; make clean-cache may delete it\n' > "$$_mt" ) && chmod 600 -- "$$_mt" && mv -f -- "$$_mt" "$$1/.alien-cache-marker"; then _mt=""; else rm -f -- "$$_mt"; _mt=""; fi; \
	return 0; }; \
derived_fetch() { { [ -n "$$1" ] && [ -f "$$1" ] && [ ! -L "$$1" ] && [ -f "$$1.sha256" ] && [ ! -L "$$1.sha256" ] && [ ! -L "$$2" ]; } || return 1; \
	_want=$$(cat -- "$$1.sha256" 2>/dev/null) || _want=""; \
	case "$$_want" in *[!0-9a-f]*|"") return 1 ;; esac; \
	[ "$${\#_want}" = 64 ] || return 1; \
	dtmp=$$(mktemp "$$3") || return 1; \
	if cp -- "$$1" "$$dtmp" && _got=$$(sha256sum -- "$$dtmp" | cut -d' ' -f1) && [ "$$_want" = "$$_got" ] && chmod 644 -- "$$dtmp" && mv -f -- "$$dtmp" "$$2"; then dtmp=""; return 0; fi; \
	rm -f -- "$$dtmp"; dtmp=""; echo "[CACHE] derived entry $$1 failed its sha256 check; regenerating" >&2; return 1; }; \
derived_store() { { [ -n "$$2" ] && [ -f "$$1" ] && [ ! -L "$$1" ]; } || return 1; _sd=$$(dirname -- "$$2"); \
	s1=$$(mktemp "$$_sd/.tmp.XXXXXX") || return 1; \
	s2=$$(mktemp "$$_sd/.tmp.XXXXXX") || { rm -f -- "$$s1"; s1=""; return 1; }; \
	if cp -- "$$1" "$$s2" && _sum=$$(sha256sum -- "$$s2" | cut -d' ' -f1) && [ -n "$$_sum" ] && \
	   printf '%s\n' "$$_sum" > "$$s1" && chmod 600 -- "$$s1" "$$s2" && mv -f -- "$$s1" "$$2.sha256"; then \
		s1=""; if mv -f -- "$$s2" "$$2"; then s2=""; return 0; fi; rm -f -- "$$2.sha256"; \
	fi; \
	[ -z "$$s1" ] || rm -f -- "$$s1"; [ -z "$$s2" ] || rm -f -- "$$s2"; s1=""; s2=""; return 1; }; \
derived_trim() { { [ -n "$$1" ] && [ -d "$$1" ] && [ ! -L "$$1" ]; } || return 0; \
	_n=$$(ls -1 -- "$$1" 2>/dev/null | grep -c '\.aln$$' || true); \
	[ "$$_n" -gt "$$2" ] || return 0; \
	ls -1t -- "$$1" 2>/dev/null | grep '\.aln$$' | tail -n +$$(($$2 + 1)) | while IFS= read -r _f; do \
		case "$$_f" in ''|.*) continue;; esac; rm -f -- "$$1/$$_f" "$$1/$$_f.sha256"; \
	done; return 0; }

SCRIPT_CACHE_SH = cache_dir="$(BUILD_CACHE_DIR)"; \
if [ "$(NO_CACHE)" = "1" ]; then \
	export ALIEN_SCRIPT_NO_CACHE=1; \
elif [ "$(NO_CACHE)" = "0" ] && [ -n "$$cache_dir" ] && [ ! -L "$$cache_dir" ]; then \
	$(CACHE_SH); \
	uid=$$(id -u); fresh=0; [ -e "$$cache_dir" ] || fresh=1; \
	if mkdir -p -m 700 -- "$$cache_dir" 2>/dev/null && \
	   [ -d "$$cache_dir" ] && [ ! -L "$$cache_dir" ] && \
	   [ "$$(stat -c '%u:%a' -- "$$cache_dir" 2>/dev/null)" = "$$uid:700" ]; then \
		cache_mark "$$cache_dir" "$$fresh"; \
		case "$$cache_dir" in /*) ALIEN_SCRIPT_CACHE="$$cache_dir/scripts" ;; *) ALIEN_SCRIPT_CACHE="$(CURDIR)/$$cache_dir/scripts" ;; esac; \
		export ALIEN_SCRIPT_CACHE; \
	else \
		export ALIEN_SCRIPT_NO_CACHE=1; \
	fi; \
else \
	export ALIEN_SCRIPT_NO_CACHE=1; \
fi

define run-render-src
set -eu; $(SCRIPT_CACHE_SH); \
if [ "$(NO_CACHE)" = "0" ]; then \
	PATH="$(TOOL_PATH)" RENDER_BIN=build/alien-render STAMP_DIR="$(BUILD_CACHE_DIR)/render-stamps" ./tools/scripts/render-src.aln -j "$(RENDER_JOBS)"; \
else \
	rst=$$(mktemp -d); trap 'rm -rf -- "$$rst"' EXIT; trap 'exit 1' HUP INT TERM; chmod 700 -- "$$rst"; \
	PATH="$(TOOL_PATH)" RENDER_BIN=build/alien-render STAMP_DIR="$$rst" ./tools/scripts/render-src.aln --force -j "$(RENDER_JOBS)"; \
fi
endef

.PHONY: all check deps compiler compiler-fast tools render-src test test-mt test-exp test-acr test-acr-a64 verify-acr verify-ml bench-acr fuzz verify examples bench update-bench-docs sync-doc-links bootstrap assemble air-m2-selftest air-m3-selftest air-m4b-selftest air-m4b-jit-selftest air-m5a-selftest air-m5b-selftest air-m6-selftest air-m6-selfhost check-deps setup-deps setup-git-merge clean clean-cache

all: build/alien-compiler tools
ifeq ($(NO_RENDER),0)
all: render-src
endif

# Both goals share one renderer invocation; parallel `make all render-src` must not run it twice.
render-src: build/alien-compiler build/alien build/alien-render build/alien-run
	@$(run-render-src)

build:
	@mkdir -p build

# Build Stage-2 self-hosted compiler (verifying exact Stage-2 == Stage-3 fixed point)
compiler: build/alien-compiler

# Incremental per-module .xao dev build of the 48-module compiler (cross-file macros + .xao cache)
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
	stage=$$(mktemp -d); \
	chmod 700 -- "$$stage"; \
	if [ "$(NO_CACHE)" = 0 ]; then \
		xao_dir="$(XAO_CACHE_DIR)"; \
		if [ -L "$$xao_dir" ]; then echo "Refusing symlinked XAO_CACHE_DIR: $$xao_dir" >&2; exit 1; fi; \
		$(CACHE_SH); \
		xfresh=0; [ -e "$$xao_dir" ] || xfresh=1; \
		mkdir -p -m 700 -- "$$xao_dir"; chmod 700 -- "$$xao_dir"; cache_mark "$$xao_dir" "$$xfresh"; \
	else \
		xao_dir="$$stage/.xao_cache"; \
	fi; \
	for m in $(COMPILER_MODULES); do printf '%s/%s\n' "$(CURDIR)" "$$m"; done > "$$stage/compiler.manifest"; \
	build/alien-link --manifest "$$stage/compiler.manifest" --out-elf "$$stage/alien-compiler-fast" --compiler "$(BOOTSTRAP_BIN)" --cache-dir "$$xao_dir" --workers "$(XAO_WORKERS)"; \
	tmp=$$(mktemp build/.cfast.XXXXXX); \
	cp -p -- "$$stage/alien-compiler-fast" "$$tmp" && chmod 755 -- "$$tmp" && mv -f -- "$$tmp" "$@"; \
	tmp=""

ifdef DARWIN_HOST
# Native macOS Apple Silicon Stage-1 -> Stage-2 -> Stage-3: each stage compiles src/xa_compiler_all.aln plus the
# `--call` dispatcher (COMPILER_MAIN) to an arm64 Mach-O object with xa-compile-air-obj-cli and links it with clang;
# the fixed point is exact Mach-O object identity, stage2.o == stage3.o.
build/alien-compiler: src/xa_compiler_all.aln $(COMPILER_MAIN) | build
	@if [ ! -x "$(BOOTSTRAP_BIN)" ]; then \
		echo "No native bootstrap compiler found; run 'make bootstrap' once on a fresh machine."; \
		exit 1; \
	fi
	@set -eu; stages=""; \
	trap '[ -z "$$stages" ] || rm -rf -- "$$stages"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	stages=$$(mktemp -d build/.bootstrap.XXXXXX); \
	printf '%s\n' "$<" "$(COMPILER_MAIN)" > "$$stages/compiler.manifest"; \
	comp="$(BOOTSTRAP_BIN)"; \
	for s in 1 2 3; do \
		"$$comp" $(DARWIN_OBJ_CLI) $(DARWIN_COMPILER_OPT) --aln-manifest "$$stages/compiler.manifest" \
			--out-obj "$$stages/stage$$s.o" > /dev/null; \
		echo "[Stage-$$s] $$stages/stage$$s.o ($$(wc -c < "$$stages/stage$$s.o" | tr -d ' ') B, built by $$comp)"; \
		if [ "$$s" != 3 ]; then \
			$(DARWIN_LINK) "$$stages/stage$$s.o" -o "$$stages/stage$$s" $(DARWIN_LDFLAGS); \
			comp="$$stages/stage$$s"; \
		fi; \
	done; \
	cmp "$$stages/stage2.o" "$$stages/stage3.o"; \
	if cmp -s "$$stages/stage1.o" "$$stages/stage2.o"; then s12="Stage-1 == Stage-2 == Stage-3"; else s12="Stage-2 == Stage-3"; fi; \
	mv -f -- "$$stages/stage2" "$@"; \
	echo "[OK] Native macOS arm64 fixed point verified ($$s12 Mach-O objects): build/alien-compiler ($$(wc -c < "$@" | tr -d ' ') B)"
else
build/alien-compiler: src/xa_compiler_all.aln | build
	@if [ ! -x "$(BOOTSTRAP_BIN)" ]; then \
		echo "No native bootstrap compiler found; run 'make bootstrap' once on a fresh machine."; \
		exit 1; \
	fi
	@set -eu; cache_dir="$(BUILD_CACHE_DIR)"; hit=0; cpath=""; cache_ok=0; src_sha=""; \
	tmp=""; ctmp=""; stmp=""; _mt=""; _ct=""; stages=""; uid=""; $(CACHE_SH); \
	trap '[ -z "$$tmp" ] || rm -f -- "$$tmp"; [ -z "$$ctmp" ] || rm -f -- "$$ctmp"; [ -z "$$stmp" ] || rm -f -- "$$stmp"; [ -z "$$_mt" ] || rm -f -- "$$_mt"; [ -z "$$_ct" ] || rm -f -- "$$_ct"; [ -z "$$stages" ] || rm -rf -- "$$stages"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	if [ "$(NO_CACHE)" = "0" ] && [ -n "$$cache_dir" ] && [ ! -L "$$cache_dir" ]; then \
		uid=$$(id -u); fresh=0; [ -e "$$cache_dir" ] || fresh=1; \
		if mkdir -p -m 700 -- "$$cache_dir" 2>/dev/null && \
		   [ -d "$$cache_dir" ] && [ ! -L "$$cache_dir" ] && \
		   [ "$$(stat -c '%u:%a' -- "$$cache_dir" 2>/dev/null)" = "$$uid:700" ]; then \
			cache_ok=1; cache_mark "$$cache_dir" "$$fresh"; \
			src_sha=$$(sha256sum -- "$<" | cut -d' ' -f1); \
			b_sha=$$(comp_sha "$(BOOTSTRAP_BIN)" "$$cache_dir"); \
			ckey=$$(printf 'compiler-v2\n%s\n%s\n' "$$b_sha" "$$src_sha" | sha256sum | cut -d' ' -f1); \
			cpath="$$cache_dir/compiler-$$ckey"; \
			if [ -f "$$cpath" ] && [ ! -L "$$cpath" ] && [ -x "$$cpath" ] && [ "$$(stat -c %u -- "$$cpath" 2>/dev/null)" = "$$uid" ]; then \
				if cache_fetch "$$cpath" "$@" build/.cached.XXXXXX; then hit=1; fi; \
			fi; \
		fi; \
	fi; \
	if [ "$$hit" = "1" ]; then \
		echo "[CACHE HIT] build/alien-compiler from $$cache_dir (sha256-checked cache entry; fixed point was verified when it was cached; NOT re-verified now; use NO_CACHE=1 to re-verify) ($$(stat -c%s build/alien-compiler) B, sha256=$$(sha256sum build/alien-compiler | cut -c1-16))"; \
	else \
		stages=$$(mktemp -d build/.bootstrap.XXXXXX); \
		"$(BOOTSTRAP_BIN)" --call xa-compile-air-m4b-elf-packed --aln-file-arg "$<" --out-elf "$$stages/stage1"; \
		"$$stages/stage1" --call xa-compile-air-m4b-elf-packed --aln-file-arg "$<" --out-elf "$$stages/stage2"; \
		"$$stages/stage2" --call xa-compile-air-m4b-elf-packed --aln-file-arg "$<" --out-elf "$$stages/stage3"; \
		cmp "$$stages/stage2" "$$stages/stage3"; \
		if [ "$$cache_ok" = "1" ] && [ -n "$$cpath" ] && \
		   [ -d "$$cache_dir" ] && [ ! -L "$$cache_dir" ] && \
		   [ "$$(stat -c '%u:%a' -- "$$cache_dir" 2>/dev/null)" = "$$uid:700" ]; then \
			if cache_store "$$stages/stage2" "$$cpath" && [ -f "$$cpath.sha256" ] && [ ! -L "$$cpath.sha256" ]; then \
				ckey2=$$(printf 'compiler-v2\n%s\n%s\n' "$$(cat -- "$$cpath.sha256")" "$$src_sha" | sha256sum | cut -d' ' -f1); \
				cpath2="$$cache_dir/compiler-$$ckey2"; \
				if [ "$$cpath2" != "$$cpath" ]; then \
					cache_store "$$stages/stage2" "$$cpath2" || true; \
				fi; \
			fi; \
		fi; \
		mv -- "$$stages/stage2" "$@"; \
		echo "[OK] Fixed point verified: build/alien-compiler ($$(stat -c%s build/alien-compiler) B, sha256=$$(sha256sum build/alien-compiler | cut -c1-16))"; \
	fi
endif

ifdef DARWIN_HOST
# Native macOS tool build: an arm64 Mach-O object from the live compiler, linked with clang. The ELF entry argument
# picks only the eval variant: xa-compile-air-m4b-elf-eval maps to --eval-host (the host actor stash ops).
define compile-native-tool
set -eu; staging=""; \
trap '[ -z "$$staging" ] || rm -rf -- "$$staging"' EXIT; \
trap 'exit 1' HUP INT TERM; \
staging=$$(mktemp -d build/.tool.XXXXXX); \
"$(COMPILER)" $(DARWIN_OBJ_CLI) $(DARWIN_TOOL_OPT) $(if $(filter xa-compile-air-m4b-elf-eval,$(1)),--eval-host) \
	--file "$<" --out-obj "$$staging/tool.o" > /dev/null; \
$(DARWIN_LINK) "$$staging/tool.o" -o "$$staging/tool" $(DARWIN_LDFLAGS); \
mv -f -- "$$staging/tool" "$@"
endef
else
define compile-native-tool
set -eu; cache_dir="$(BUILD_CACHE_DIR)"; cpath=""; hit=0; cache_ok=0; \
tmp=""; ctmp=""; stmp=""; _mt=""; _ct=""; staging=""; uid=""; $(CACHE_SH); \
trap '[ -z "$$tmp" ] || rm -f -- "$$tmp"; [ -z "$$ctmp" ] || rm -f -- "$$ctmp"; [ -z "$$stmp" ] || rm -f -- "$$stmp"; [ -z "$$_mt" ] || rm -f -- "$$_mt"; [ -z "$$_ct" ] || rm -f -- "$$_ct"; [ -z "$$staging" ] || rm -rf -- "$$staging"' EXIT; \
trap 'exit 1' HUP INT TERM; \
if [ "$(NO_CACHE)" = "0" ] && [ -n "$$cache_dir" ] && [ ! -L "$$cache_dir" ]; then \
	uid=$$(id -u); fresh=0; [ -e "$$cache_dir" ] || fresh=1; \
	if mkdir -p -m 700 -- "$$cache_dir" 2>/dev/null && \
	   [ -d "$$cache_dir" ] && [ ! -L "$$cache_dir" ] && \
	   [ "$$(stat -c '%u:%a' -- "$$cache_dir" 2>/dev/null)" = "$$uid:700" ]; then \
		cache_ok=1; cache_mark "$$cache_dir" "$$fresh"; \
		c_sha=$$(comp_sha "$(COMPILER)" "$$cache_dir"); \
		ckey=$$(printf 'tool-v2\n%s\n%s\n%s\n' "$$c_sha" "$(1)" "$$(sha256sum -- "$<" | cut -d' ' -f1)" | sha256sum | cut -d' ' -f1); \
		cpath="$$cache_dir/tool-$$ckey"; \
		if [ -f "$$cpath" ] && [ ! -L "$$cpath" ] && [ -x "$$cpath" ] && [ "$$(stat -c %u -- "$$cpath" 2>/dev/null)" = "$$uid" ]; then \
			if cache_fetch "$$cpath" "$@" build/.toolc.XXXXXX; then hit=1; fi; \
		fi; \
	fi; \
fi; \
if [ "$$hit" = "0" ]; then \
	staging=$$(mktemp -d build/.tool.XXXXXX); \
	"$(COMPILER)" --call "$(1)" --aln-file-arg "$<" --out-elf "$$staging/tool"; \
	if [ "$$cache_ok" = "1" ] && [ -n "$$cpath" ] && \
	   [ -d "$$cache_dir" ] && [ ! -L "$$cache_dir" ] && \
	   [ "$$(stat -c '%u:%a' -- "$$cache_dir" 2>/dev/null)" = "$$uid:700" ]; then \
		cache_store "$$staging/tool" "$$cpath" || true; \
	fi; \
	mv -- "$$staging/tool" "$@"; \
fi
endef
endif

# Build all 14 native Alien tools (self-hosted: no gcc/as/ld/libc/Python; ordered LPT for optimal `make -j` scheduling)
tools: build/alien-test build/alien build/alien-lean build/alien-air-eval build/alien-verify build/alien-eval build/alien-render build/alien-link build/alien-opt build/alien-fmt build/alien-ir-verify build/alien-fuzz build/alien-run build/alien-runner

build/alien: tools/xa_cli.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/alien-link: tools/xa_xao_linker.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/alien-eval: tools/xa_eval_ext.aln $(compiler-prereq) | build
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

build/alien-opt: tools/xa_opt.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/alien-test: tools/xa_self_test.aln $(compiler-prereq) | build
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

# alien-render is split across tools/render/*.aln shards plus the tools/xa_render.aln driver (last: every macro a
# shard uses is already defined above it). They are concatenated, in this order, into the gitignored
# build/xa_render_all.aln, which is the single compilation unit the renderer has always been.
build/xa_render_all.aln: $(RENDER_MODULES) Makefile | build
	@set -eu; tmp=$$(mktemp build/.xa_render_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	cat -- $(RENDER_MODULES) > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

build/alien-render: build/xa_render_all.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/alien-fuzz: tools/xa_fuzz.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/alien-ir-verify: tools/xa_ir_verify.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/alien-fmt: tools/xa_fmt.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/alien-run: tools/xa_run.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

RUNNER_SRCS := tools/xa_run_tests.aln lib/exp/str.aln lib/exp/cli.aln lib/exp/sh.aln lib/exp/testkit.aln
build/alien-runner: $(RUNNER_SRCS) build/alien $(compiler-prereq) | build
	@set -eu; cache_dir="$(BUILD_CACHE_DIR)"; cpath=""; hit=0; cache_ok=0; \
	tmp=""; ctmp=""; stmp=""; _mt=""; _ct=""; staging=""; uid=""; $(CACHE_SH); \
	trap '[ -z "$$tmp" ] || rm -f -- "$$tmp"; [ -z "$$ctmp" ] || rm -f -- "$$ctmp"; [ -z "$$stmp" ] || rm -f -- "$$stmp"; [ -z "$$_mt" ] || rm -f -- "$$_mt"; [ -z "$$_ct" ] || rm -f -- "$$_ct"; [ -z "$$staging" ] || rm -rf -- "$$staging"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	if [ "$(NO_CACHE)" = "0" ] && [ -n "$$cache_dir" ] && [ ! -L "$$cache_dir" ]; then \
		uid=$$(id -u); fresh=0; [ -e "$$cache_dir" ] || fresh=1; \
		if mkdir -p -m 700 -- "$$cache_dir" 2>/dev/null && \
		   [ -d "$$cache_dir" ] && [ ! -L "$$cache_dir" ] && \
		   [ "$$(stat -c '%u:%a' -- "$$cache_dir" 2>/dev/null)" = "$$uid:700" ]; then \
			cache_ok=1; cache_mark "$$cache_dir" "$$fresh"; \
			c_sha=$$(comp_sha "$(COMPILER)" "$$cache_dir"); \
			a_sha=$$(comp_sha "build/alien" "$$cache_dir"); \
			s_sha=$$(sha256sum -- $(RUNNER_SRCS) | sha256sum | cut -d' ' -f1); \
			ckey=$$(printf 'tool-v2\n%s\n%s\nalien-runner\n%s\n' "$$c_sha" "$$a_sha" "$$s_sha" | sha256sum | cut -d' ' -f1); \
			cpath="$$cache_dir/tool-$$ckey"; \
			if [ -f "$$cpath" ] && [ ! -L "$$cpath" ] && [ -x "$$cpath" ] && [ "$$(stat -c %u -- "$$cpath" 2>/dev/null)" = "$$uid" ]; then \
				if cache_fetch "$$cpath" "$@" build/.toolc.XXXXXX; then hit=1; fi; \
			fi; \
		fi; \
	fi; \
	if [ "$$hit" = "0" ]; then \
		staging=$$(mktemp -d build/.tool.XXXXXX); \
		build/alien --lib-dir lib --compiler "$(COMPILER)" --file tools/xa_run_tests.aln --bin "$$staging/tool"; \
		if [ "$$cache_ok" = "1" ] && [ -n "$$cpath" ] && \
		   [ -d "$$cache_dir" ] && [ ! -L "$$cache_dir" ] && \
		   [ "$$(stat -c '%u:%a' -- "$$cache_dir" 2>/dev/null)" = "$$uid:700" ]; then \
			cache_store "$$staging/tool" "$$cpath" || true; \
		fi; \
		mv -- "$$staging/tool" "$@"; \
	fi

# Keep the generation rule available to native and cold bootstrap builds.
# An explicit assembly request also checks a newer, independently edited aggregate.
ifneq ($(filter assemble,$(MAKECMDGOALS)),)
.PHONY: force-assemble
src/xa_compiler_all.aln: force-assemble
endif
src/xa_compiler_all.aln: $(COMPILER_MODULES) Makefile
	@set -eu; tmp=$$(mktemp src/.xa_compiler_all.XXXXXX); \
	trap 'rm -f -- "$$tmp"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	first=1; for module in $(COMPILER_MODULES); do \
		if [ "$$first" = 0 ]; then printf '\n'; fi; \
		cat -- "$$module"; first=0; \
	done > "$$tmp"; \
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" -eq 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -f -- "$$tmp" "$@"; fi

assemble: src/xa_compiler_all.aln

# Regenerate (or --check) the x86-64 runtime template shards in src/xa_air_rt_x64_tmpl_*.aln with the LIVE backend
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
		name=$${m#src/xa_air_rt_x64_tmpl_}; name=$${name%.aln}; \
		awk -v b=";; BEGIN GENERATED AIR-M4B RUNTIME $$name" -v e=";; END GENERATED AIR-M4B RUNTIME $$name" \
		    '$$0 == b { nb++; lb = NR } $$0 == e { ne++; le = NR } END { exit !(nb == 1 && ne == 1 && lb < le) }' "$$m" 2>/dev/null || { \
			echo "[CACHE] $$m is unreadable or lacks exactly one ordered BEGIN/END GENERATED marker pair; bypassing the shared derived cache" >&2; \
			return 1; }; \
	done; }; \
	if [ -n "$$cdir" ] && [ -x "$(COMPILER)" ] && [ -x build/alien ] && [ -x build/alien-run ] && tmpl_markers_ok && \
	   keysrc=$$(sha256sum -- Makefile "$(COMPILER)" build/alien build/alien-run $(TMPL_GEN_SRCS) $(TMPL_NON_SHARD_MODULES) 2>/dev/null) && \
	   shard_key=$$(for m in $(TMPL_SHARDS); do \
	       name=$${m#src/xa_air_rt_x64_tmpl_}; name=$${name%.aln}; \
	       awk -v b=";; BEGIN GENERATED AIR-M4B RUNTIME $$name" -v e=";; END GENERATED AIR-M4B RUNTIME $$name" \
	           '$$0 == b { inside = 1; print; next } $$0 == e { inside = 0; print; next } !inside { print }' "$$m"; \
	       printf '\0%s\0\n' "$$m"; \
	   done | sha256sum | cut -d' ' -f1); then \
		key=$$(printf 'templates-v4\n%s\n%s\n' "$$keysrc" "$$shard_key" | sha256sum | cut -d' ' -f1); \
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
test: all
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" CC="$(CC)" MAKE="$(MAKE)" build/alien-runner test

# Opt-in multi-target smoke gate. Each script reports missing optional host tools as SKIP.
ifdef DARWIN_HOST
# On a macOS Apple Silicon host: the native host checks, then the Apple Phase 2B suite with --no-skip against the real
# SDK (SDKROOT defaults to `xcrun --show-sdk-path`).
test-mt: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" $(TIMEOUT_120) build/alien-run --lib-dir lib tests/multi_target/macos_host_test.aln --no-skip
	@set -eu; $(SCRIPT_CACHE_SH); if [ -z "$${SDKROOT:-}" ]; then SDKROOT=$$(xcrun --show-sdk-path 2>/dev/null || true); export SDKROOT; fi; \
	PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/multi_target/phase2b_apple_test.aln --no-skip
else
test-mt: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib tools/scripts/mt-swarm.aln selftest
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib tests/multi_target/mt_fuzz_oracle.aln --seed 42 --iters 2
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" timeout 120 build/alien-run --lib-dir lib tests/multi_target/ffi_polish_test.aln
endif

# Run only the lib/exp suites (also part of `make test` via alien-runner): json/path/jsonl/sse/jsonrpc, fs_safe,
# str/sjson/cli (+ raising paths) and sh/bench/testkit across -O1/-O2/GC64K/air-m4b, plus Lean extraction of exp.path
test-exp: build/alien-compiler build/alien build/alien-run build/alien-eval build/alien-air-eval
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/run_exp_pkg_test.aln all

# Run the opt-in ACR (Alien Concurrent Runtime) x86-64 test, fairness ablation, parity & scale suite
test-acr: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/acr/run-acr-tests.aln --strict
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/acr/t_perf_acr_compile.aln

# Verify all Lean 4 formal proofs for ACR runtime protocols, Raft safety, and CRDT convergence (0 sorry/axiom)
# `run_verify.aln --verify-acr-file` runs the static proof gate on each ACR proof file (forbidden tokens,
# import/attribute/set_option allowlists, no macros), then `lean -DwarningAsError=true`, which must exit 0. A file with
# no `#print axioms` command must make Lean print nothing (a warning a file-level `set_option warningAsError false`
# demoted, or any other message, fails the gate); a file with one (SessionSafety, DirectHandoff) must audit every public theorem,
# and Lean must print exactly those axiom reports, with only propext/Classical.choice/Quot.sound and no other line.
verify-acr: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	for req in AcrProtocols CrdtSec DirectHandoff RaftSafety SessionSafety SlabDetachment; do \
		[ -f "bench/verify/acr/$$req.lean" ] || { echo "ERROR: missing bench/verify/acr/$$req.lean" >&2; exit 1; }; \
	done; \
	found=0; \
	for f in bench/verify/acr/*.lean; do \
		[ -f "$$f" ] || continue; \
		found=1; \
		echo "[verify-acr] $$f"; \
		./bench/verify/run_verify.aln --verify-acr-file "$$f" || { echo "ERROR: proof gate rejected $$f" >&2; exit 1; }; \
	done; \
	[ "$$found" = "1" ] || { echo "ERROR: no bench/verify/acr/*.lean files found" >&2; exit 1; }

# Run the opt-in ACR AArch64 compilation & QEMU verification suite
# QEMU_AARCH64=<path> overrides the qemu-aarch64 lookup (default: /usr/bin, /bin, /usr/local/bin, then PATH).
QEMU_AARCH64 ?=
test-acr-a64: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/acr/run-acr-a64-tests.aln $(if $(QEMU_AARCH64),--qemu "$(QEMU_AARCH64)")

# Run the opt-in ACR vs stock air-m4b head-to-head actor benchmark harness
bench-acr: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib bench/acr/run_acr_bench.aln

air-m2-selftest: build/alien-compiler build/alien build/alien-air-eval build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/run_air_m2_selftest.aln

air-m3-selftest: build/alien-compiler build/alien build/alien-air-eval build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/run_air_m3_selftest.aln

air-m4b-selftest: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/run_air_m4b_selftest.aln

# x86-64 W^X JIT gate: live JIT/sandboxes/defmacro, CLI --jit-aln (x86-64 + aarch64 via qemu-aarch64), PT_NOTE
# capability checks, and the compiler self-hosting defmacro to a fixed point
air-m4b-jit-selftest: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/run_air_m4b_jit_selftest.aln

air-m5a-selftest: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/run_air_m5a_selftest.aln

air-m5b-selftest: build/alien-compiler build/alien build/alien-link build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/run_air_m5b_selftest.aln

# Feature checks: contracts/trace/profile/driver flags/XAO7/stage0 entry
air-m6-selftest: build/alien-compiler build/alien build/alien-link build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/air_m6_features_test.aln

# Self-host: exact Stage-2 == Stage-3 plus Stage-2 manifest/daemon/profile/trace/contracts
air-m6-selfhost: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/air_m6_selfhost.aln

# Run the consolidated full verification gate (test + examples + verify, zero duplicate runs)
check: all
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" CC="$(CC)" MAKE="$(MAKE)" build/alien-runner all

# Run pure-Alien differential fuzzer with Lean 4 oracle
fuzz: all
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-runner fuzz

# Regenerate all 11 managed benchmark outputs (7 SVG charts under docs/assets/bench-*.svg plus README.md, docs/benchmarks.md, docs/concurrency-guide.md, and docs/ML-GUIDE.md; pure Alien, zero python3)
update-bench-docs: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tools/scripts/update-bench-docs.aln

# Synchronize shifted #L<line> source deep links and verify doc links/anchors (pure Alien, zero python3)
sync-doc-links: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tools/scripts/sync-doc-links.aln

# Verify the Alien-ML Lean 4 proofs bench/verify/ml/*.lean (arena/plan memory safety, lossless speculative decoding,
# Q8_0/Q4 quantization bounds). Each file goes through `run_verify.aln --verify-acr-file`, the proof gate verify-acr
# uses (its static scan, then `lean -DwarningAsError=true`, which must exit 0 and print nothing); then the m13 driver
# checks theorem counts, the Neon R32 bypass regression (each fixture must fail that gate) and the gate again on each
# file plus one `#print axioms` per theorem (every public theorem audited, standard axioms only).
# FAILS, exit 1, if lean is missing, like verify-acr: the proofs are the point of this target.
verify-ml: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	for req in ArenaPlanProofs QuantBoundProofs SpecDecodeProofs; do \
		[ -f "bench/verify/ml/$$req.lean" ] || { echo "ERROR: missing bench/verify/ml/$$req.lean" >&2; exit 1; }; \
	done; \
	for f in bench/verify/ml/*.lean; do \
		echo "[verify-ml] $$f"; \
		./bench/verify/run_verify.aln --verify-acr-file "$$f" || { echo "ERROR: proof gate rejected $$f" >&2; exit 1; }; \
	done; \
	build/alien-run --lib-dir lib tests/ml/m13_lean_ml_proofs_test.aln --require-lean

# Run Lean 4 formal verifiability benchmark (FAILS, exit 1, if lean is missing: the proof stages are the point of this target; pure Alien harness, zero python3)
verify: all verify-acr verify-ml
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-runner deps
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" UPDATE_BENCH_DOCS=0 ./bench/verify/run_verify.aln
	@if [ "$${UPDATE_BENCH_DOCS:-1}" = "1" ]; then $(MAKE) update-bench-docs; fi

# Run 7-language head-to-head benchmark (Alien vs Python vs Node.js vs C vs Rust vs Go vs Erlang)
# bench/run_bench.aln gates update-bench-docs on full 7-language runs and honors UPDATE_BENCH_DOCS=0.
bench: all
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-runner deps
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./bench/run_bench.aln

# Build and run all pure-Lisp showcase examples
examples: all
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-runner examples

# Cold first-time Stage-0 bootstrap on a fresh Linux x86-64 host. EXCEPTION to the kernel-only rule for the compiler: it needs a C11
# compiler ($(CC)) + libm once to build tools/bootstrap/stage0_vm.c; after Stage-1 no gcc/as/ld/libc/Python is ever used.
ifdef DARWIN_HOST
# Cold bootstrap on macOS Apple Silicon: build/alien-bootstrap is a native arm64 Mach-O Stage-1 compiler, linked by
# clang from BOOTSTRAP_OBJ (a Mach-O object cross-built elsewhere, e.g. on Linux with
# `build/alien-compiler --call xa-compile-air-obj-cli -- --target aarch64-apple-darwin -O2 --aln-manifest <m> --out-obj
# stage1_macos.o`, where <m> lists src/xa_compiler_all.aln and tools/cli/xa_compiler_main.aln) or, without it, compiled
# by the C Stage-0 VM (tools/bootstrap/stage0_vm.c built with Apple clang); `make compiler` then self-hosts it to the
# Mach-O fixed point.
BOOTSTRAP_OBJ ?=
bootstrap: build src/xa_compiler_all.aln $(COMPILER_MAIN)
	@set -eu; s0d=$$(mktemp -d build/.stage0.XXXXXX); \
	trap 'rm -rf -- "$$s0d"' EXIT; trap 'exit 1' HUP INT TERM; \
	if [ -n "$(BOOTSTRAP_OBJ)" ]; then \
		echo "[bootstrap] linking $(BOOTSTRAP_OBJ) into build/alien-bootstrap"; \
		cp -- "$(BOOTSTRAP_OBJ)" "$$s0d/stage1.o"; \
	else \
		$(CC) -O2 -std=c11 -Wall -Wextra -o "$$s0d/stage0_vm" tools/bootstrap/stage0_vm.c -lm; \
		echo "[Stage-0] compiling src/xa_compiler_all.aln + $(COMPILER_MAIN) to an arm64 Mach-O object in the C VM..."; \
		"$$s0d/stage0_vm" src/xa_compiler_all.aln "(xa-compile-air-obj-opts (xa-obj-read-forms-loop (list \"src/xa_compiler_all.aln\" \"$(COMPILER_MAIN)\") nil) \"aarch64-apple-darwin\" \"$$s0d/stage1.o\" nil \"\" nil nil \"$(MACOS_MINOS)\" nil \"all\" t $(if $(filter -O2,$(DARWIN_COMPILER_OPT)),t,nil) nil nil 4194304)" > /dev/null; \
	fi; \
	$(DARWIN_LINK) "$$s0d/stage1.o" -o build/alien-bootstrap $(DARWIN_LDFLAGS); \
	echo "[OK] build/alien-bootstrap ($$(wc -c < build/alien-bootstrap | tr -d ' ') B)"; \
	rm -f build/alien-compiler
	$(MAKE) BOOTSTRAP_BIN=build/alien-bootstrap build/alien-compiler
	$(MAKE) COMPILER=build/alien-compiler tools
else
bootstrap: build src/xa_compiler_all.aln
	@set -eu; s0d=$$(mktemp -d build/.stage0.XXXXXX); \
	trap 'rm -rf -- "$$s0d"' EXIT; trap 'exit 1' HUP INT TERM; \
	PATH="$$HOME/.local/bin:$$PATH" $(CC) -O2 -std=c11 -Wall -Wextra -o "$$s0d/stage0_vm" tools/bootstrap/stage0_vm.c -lm; \
	"$$s0d/stage0_vm" --bootstrap src/xa_compiler_all.aln build/alien-compiler
	$(MAKE) COMPILER=build/alien-compiler tools
endif

# Check or install optional dev/test/verify/bench host dependencies (supports rootless ~/.local)
check-deps:
	./tools/scripts/setup-deps.sh --check

setup-deps:
	./tools/scripts/setup-deps.sh

# Register the zero-conflict merge driver for the generated files .gitattributes marks merge=alien-derived
# (src/xa_compiler_all.aln, src/xa_air_rt_x64_tmpl*.aln, docs/rendered/*/**). Idempotent, local to this checkout.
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
	rm -rf build .xao_cache

# Delete BUILD_CACHE_DIR, XAO_CACHE_DIR and the derived cache. Each one must be a plain directory carrying the
# .alien-cache-marker the Makefile drops. A cache path that is itself a symlink is refused, so its target is never
# deleted; a symlinked parent directory (such as ~/.cache) is fine, as it is for alien-link. "/", $HOME, the working
# tree and any directory containing it are refused after resolving symlinks. The quoted case pattern compares the
# resolved paths literally (no glob or backslash-escape processing).
clean-cache:
	@set -u; macros=; derived="$${DERIVED_CACHE_DIR%/}"; \
	if [ -n "$$derived" ]; then \
		case "$$derived" in /*) abs="$$derived" ;; *) abs="$$PWD/$$derived" ;; esac; \
		if [ "$$(realpath -m -- "$$abs" 2>/dev/null)" = "$$abs" ]; then macros="$$derived/macros"; fi; \
	fi; \
	for raw in "$$macros" "$(BUILD_CACHE_DIR)" "$(XAO_CACHE_DIR)" "$$DERIVED_CACHE_DIR"; do \
		[ -n "$$raw" ] || continue; \
		while [ "$$raw" != "/" ] && [ "$$raw" != "$${raw%/}" ]; do raw="$${raw%/}"; done; \
		if [ -L "$$raw" ]; then echo "[clean-cache] refusing '$$raw': it is a symlink, not a plain directory" >&2; continue; fi; \
		[ -e "$$raw" ] || continue; \
		if [ ! -d "$$raw" ]; then echo "[clean-cache] refusing '$$raw': not a plain directory" >&2; continue; fi; \
		d=$$(realpath -m -- "$$raw" 2>/dev/null || printf '%s' "$$raw"); \
		cur=$$(realpath -m -- "$(CURDIR)" 2>/dev/null || printf '%s' "$(CURDIR)"); \
		home=$$(realpath -m -- "$$HOME" 2>/dev/null || printf '%s' "$$HOME"); \
		case "$$cur/" in "$$d"/*) echo "[clean-cache] refusing '$$raw': it contains the working tree" >&2; continue;; esac; \
		if [ "$$d" = "/" ] || [ "$$d" = "$$home" ] || [ "$$d" = "$$cur" ]; then echo "[clean-cache] refusing unsafe cache dir '$$raw'" >&2; continue; fi; \
		if [ -f "$$raw/.alien-cache-marker" ] && [ ! -L "$$raw/.alien-cache-marker" ]; then \
			if rm -rf -- "$$raw" && [ ! -e "$$raw" ]; then echo "[clean-cache] removed $$raw"; else echo "[clean-cache] failed to remove '$$raw'" >&2; fi; \
		else echo "[clean-cache] refusing '$$raw': no .alien-cache-marker; remove it manually if it is really a cache" >&2; fi; \
	done

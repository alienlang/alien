# (\ /) Alien -- Agent Language: Immutable, Effect-safe, Native
# Day-to-day toolchain (compile, link, test, fmt, render, eval, native verifier, script runner): zero gcc, zero as/ld,
# zero libc, zero Python. Two stated exceptions: the one-time cold `make bootstrap` needs a C11 compiler + libm, and
# `make verify` needs lean (it fails closed without it; zero python3).

CC ?= cc
COMPILER ?= build/alien-compiler
BOOTSTRAP_BIN ?= build/alien-compiler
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
COMPILER_MODULES := $(addprefix src/xa_,ir_asm.aln obj_elf.aln obj_macho.aln obj_coff.aln obj_wasm.aln stdlib.aln stdlib_embed.aln air.aln air_lower.aln ffi_abi.aln air_rt.aln air_rt_pal.aln air_rt_pal_win.aln air_rt_w1_num.aln air_rt_w1_data.aln air_rt_w1_sys.aln air_rt_w2_sb.aln air_rt_w2_par.aln air_rt_x64_tmpl.aln air_rt_x64_tmpl_core.aln air_rt_x64_tmpl_num.aln air_rt_x64_tmpl_data.aln air_rt_x64_tmpl_sys.aln air_rt_x64_tmpl_sb.aln air_rt_x64_tmpl_par.aln air_rt_x64_tmpl_pal.aln air_opt.aln air_ra.aln be_x64.aln be_a64.aln be_wasm.aln comp_analysis.aln comp_mod.aln acr_driver.aln acr_x64_switch.aln acr_a64_switch.aln acr_links.aln acr_runtime.aln acr_dirty_io.aln acr_reactor.aln acr_par.aln acr_pass.aln acr_compile.aln acr_compile_a64.aln)

# Shell helpers for the build/XAO caches (expanded at the top of each cache recipe).
#  cache_mark DIR FRESH: atomically drop the ownership marker .alien-cache-marker (mode 600 whatever the caller's umask,
#     so alien-link accepts the cache dir) that `make clean-cache` requires, only when the Makefile just created DIR
#     (FRESH=1) or DIR is empty / holds nothing but cache-shaped entries.
#  cache_store SRC DEST: atomically publish DEST.sha256 BEFORE DEST (mode 755) so concurrent `make -j` readers never see
#     an entry without its verified sidecar.
#  cache_fetch ENTRY DEST TMPL: copy ENTRY out of the cache only if its content matches ENTRY.sha256.
#  comp_sha COMPILER CACHE_DIR: compute sha256 of COMPILER once per (dev,inode,size,ns-mtime,ns-ctime) across `make -j`.
CACHE_SH = cache_mark() { _d="$$1"; [ -f "$$_d/.alien-cache-marker" ] && return 0; if [ "$$2" != 1 ]; then for _e in "$$_d"/* "$$_d"/.[!.]*; do [ -e "$$_e" ] || continue; case "$${_e\#\#*/}" in compiler-*|tool-*|render-stamps|scripts|.comp-sha*|.tmp.*) ;; *) return 0;; esac; done; fi; _mt=$$(mktemp "$$_d/.tmp.mark.XXXXXX") || return 0; if ( umask 077; printf 'alien cache directory created by the Makefile; make clean-cache may delete it\n' > "$$_mt" ) && chmod 600 -- "$$_mt" && mv -f -- "$$_mt" "$$_d/.alien-cache-marker"; then _mt=""; else rm -f -- "$$_mt"; _mt=""; fi; return 0; }; \
cache_store() { ctmp=$$(mktemp "$$cache_dir/.tmp.XXXXXX") || return 1; stmp=$$(mktemp "$$cache_dir/.tmp.XXXXXX") || { rm -f -- "$$ctmp"; ctmp=""; return 1; }; if cp -p -- "$$1" "$$ctmp" && chmod 755 -- "$$ctmp" && sha256sum -- "$$ctmp" | cut -d' ' -f1 > "$$stmp" && mv -f -- "$$stmp" "$$2.sha256"; then stmp=""; if mv -f -- "$$ctmp" "$$2"; then ctmp=""; return 0; fi; rm -f -- "$$2.sha256"; fi; [ -z "$$ctmp" ] || rm -f -- "$$ctmp"; [ -z "$$stmp" ] || rm -f -- "$$stmp"; ctmp=""; stmp=""; return 1; }; \
cache_fetch() { tmp=$$(mktemp "$$3"); if cp -P -- "$$1" "$$tmp" 2>/dev/null && [ -f "$$1.sha256" ] && [ ! -L "$$1.sha256" ] && [ "$$(cat -- "$$1.sha256" 2>/dev/null)" = "$$(sha256sum -- "$$tmp" | cut -d' ' -f1)" ] && chmod 755 -- "$$tmp" && mv -f -- "$$tmp" "$$2"; then tmp=""; return 0; fi; rm -f -- "$$tmp"; tmp=""; echo "[CACHE] entry $$1 failed its sha256 check (missing/corrupt sidecar); rebuilding" >&2; return 1; }; \
comp_sha() { _cid=$$(stat -Lc '%d.%i.%s.%y.%z' -- "$$1" 2>/dev/null | tr ' :+/' '____'); _cf="$$2/.comp-sha.$$_cid"; if [ -n "$$_cid" ] && [ -f "$$_cf" ] && [ ! -L "$$_cf" ]; then _cs=$$(cat -- "$$_cf" 2>/dev/null || true); case "$$_cs" in *[!0-9a-f]*) ;; *) if [ "$${\#_cs}" = 64 ]; then printf '%s' "$$_cs"; return 0; fi ;; esac; fi; _cs=$$(sha256sum -- "$$1" | cut -d' ' -f1); if [ -n "$$_cid" ]; then _ct=$$(mktemp "$$2/.tmp.cs.XXXXXX" 2>/dev/null || true); if [ -n "$$_ct" ]; then if printf '%s\n' "$$_cs" > "$$_ct" && chmod 600 -- "$$_ct" && mv -f -- "$$_ct" "$$_cf" 2>/dev/null; then _ct=""; else rm -f -- "$$_ct"; _ct=""; fi; fi; fi; printf '%s' "$$_cs"; }

TOOL_PATH := $(CURDIR)/build:$$HOME/.local/bin:$$HOME/.local/lean4/bin:$$HOME/.elan/bin:$$HOME/.cargo/bin:$$PATH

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

.PHONY: all check deps compiler compiler-fast tools render-src test test-exp test-acr test-acr-a64 verify-acr bench-acr fuzz verify examples bench update-bench-docs sync-doc-links bootstrap assemble air-m2-selftest air-m3-selftest air-m4b-selftest air-m4b-jit-selftest air-m5a-selftest air-m5b-selftest air-m6-selftest air-m6-selfhost check-deps setup-deps clean clean-cache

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

# Incremental per-module .xao dev build of the 29-module compiler (cross-file macros + .xao cache)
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

# Build all 14 native Alien tools (self-hosted: no gcc/as/ld/libc/Python; ordered LPT for optimal `make -j` scheduling)
tools: build/alien-test build/alien build/alien-lean build/alien-air-eval build/alien-verify build/alien-eval build/alien-render build/alien-link build/alien-opt build/alien-fmt build/alien-ir-verify build/alien-fuzz build/alien-run build/alien-runner

build/alien: tools/xa_cli.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/alien-link: tools/xa_xao_linker.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/alien-eval: tools/xa_eval_ext.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-eval)

build/alien-air-eval: tools/xa_air_eval.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/alien-opt: tools/xa_opt.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/alien-test: tools/xa_self_test.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/alien-lean: tools/xa_lean.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/alien-verify: tools/xa_verify.aln $(compiler-prereq) | build
	@$(call compile-native-tool,xa-compile-air-m4b-elf-packed)

build/alien-render: tools/xa_render.aln $(compiler-prereq) | build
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
	if [ "$$(tail -c 1 "$$tmp" | wc -l)" = 0 ]; then printf '\n' >> "$$tmp"; fi; \
	chmod 644 "$$tmp"; \
	if ! cmp -s "$$tmp" "$@"; then mv -fT -- "$$tmp" "$@"; fi

assemble: src/xa_compiler_all.aln

# Regenerate (or --check) the x86-64 runtime template shards in src/xa_air_rt_x64_tmpl_*.aln with the LIVE backend
# (tests/run_air_m4b_gen_templates.aln: strict BEGIN/END markers per shard, everything outside the regions kept, and
# only the shards whose bytes changed rewritten). Run it after any change to the portable runtime, the AIR pipeline or
# the x86-64 backend; tests/run_air_m4b_selftest.aln fails while stale.
# air-m4b-templates / air-m4b-templates-check are aliases.
.PHONY: templates templates-check air-m4b-templates air-m4b-templates-check
templates: assemble | build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" COMPILER="$(COMPILER)" ./tests/run_air_m4b_gen_templates.aln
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

# Run only the lib/exp suites (also part of `make test` via alien-runner): json/path/jsonl/sse/jsonrpc, fs_safe,
# str/sjson/cli (+ raising paths) and sh/bench/testkit across -O1/-O2/GC64K/air-m4b, plus Lean extraction of exp.path
test-exp: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tests/run_exp_pkg_test.aln all

# Run the opt-in ACR (Alien Concurrent Runtime) x86-64 test, fairness ablation, parity & scale suite
test-acr: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/acr/run-acr-tests.aln --strict
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/acr/t_perf_acr_compile.aln

# Verify all Lean 4 formal proofs for ACR runtime protocols, Raft safety, and CRDT convergence (0 sorry/axiom)
verify-acr:
	@set -eu; PATH="$(TOOL_PATH)"; \
	command -v lean >/dev/null 2>&1 || { echo "ERROR: lean not found in PATH" >&2; exit 1; }; \
	found=0; \
	for f in bench/verify/acr/*.lean; do \
		[ -f "$$f" ] || continue; \
		found=1; \
		echo "[verify-acr] $$f"; \
		if awk 'BEGIN{d=0}{s=$$0;out="";while(length(s)>0){if(d>0){i=index(s,"/-");j=index(s,"-/");if(j==0){s=""}else if(i>0&&i<j){d++;s=substr(s,i+2)}else{d--;s=substr(s,j+2)}}else{i=index(s,"/-");k=index(s,"--");if(k>0&&(i==0||k<i)){out=out substr(s,1,k-1);s=""}else if(i>0){out=out substr(s,1,i-1);d++;s=substr(s,i+2)}else{out=out s;s=""}}}print out}' "$$f" \
		   | grep -Eq '\b(sorry|sorryAx|axiom|admit|native_decide)\b'; then \
			echo "ERROR: forbidden sorry/axiom/admit/native_decide in $$f" >&2; exit 1; \
		fi; \
		lean -DwarningAsError=true "$$f"; \
	done; \
	[ "$$found" = "1" ] || { echo "ERROR: no bench/verify/acr/*.lean files found" >&2; exit 1; }

# Run the opt-in ACR AArch64 compilation & QEMU verification suite
test-acr-a64: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-run --lib-dir lib tests/acr/run-acr-a64-tests.aln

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

# Regenerate benchmark SVG charts (docs/assets/bench-*.svg) and auto-updated tables in README.md + docs/benchmarks.md (pure Alien, zero python3)
update-bench-docs: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tools/scripts/update-bench-docs.aln

# Synchronize shifted #L<line> source deep links and verify doc links/anchors (pure Alien, zero python3)
sync-doc-links: build/alien-compiler build/alien build/alien-run
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./tools/scripts/sync-doc-links.aln

# Run Lean 4 formal verifiability benchmark (FAILS, exit 1, if lean is missing: the proof stages are the point of this target; pure Alien harness, zero python3)
verify: all verify-acr
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-runner deps
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" UPDATE_BENCH_DOCS=0 ./bench/verify/run_verify.aln
	@if [ "$${UPDATE_BENCH_DOCS:-1}" = "1" ]; then $(MAKE) update-bench-docs; fi

# Run 6-language head-to-head benchmark (Alien vs Python vs C vs Rust vs Go vs Erlang)
# bench/run_bench.aln gates update-bench-docs on full GCC+Rust arms and honors UPDATE_BENCH_DOCS=0.
bench: all
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-runner deps
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" ./bench/run_bench.aln

# Build and run all pure-Lisp showcase examples
examples: all
	@set -eu; $(SCRIPT_CACHE_SH); PATH="$(TOOL_PATH)" build/alien-runner examples

# Cold first-time Stage-0 bootstrap on a fresh Linux x86-64 host. EXCEPTION to the kernel-only rule for the compiler: it needs a C11
# compiler ($(CC)) + libm once to build tools/bootstrap/stage0_vm.c; after Stage-1 no gcc/as/ld/libc/Python is ever used.
bootstrap: build src/xa_compiler_all.aln
	@set -eu; s0d=$$(mktemp -d build/.stage0.XXXXXX); \
	trap 'rm -rf -- "$$s0d"' EXIT; trap 'exit 1' HUP INT TERM; \
	PATH="$$HOME/.local/bin:$$PATH" $(CC) -O2 -std=c11 -Wall -Wextra -o "$$s0d/stage0_vm" tools/bootstrap/stage0_vm.c -lm; \
	"$$s0d/stage0_vm" --bootstrap src/xa_compiler_all.aln build/alien-compiler
	$(MAKE) COMPILER=build/alien-compiler tools

# Check or install optional dev/test/verify/bench host dependencies (supports rootless ~/.local)
check-deps:
	./tools/scripts/setup-deps.sh --check

setup-deps:
	./tools/scripts/setup-deps.sh

clean:
	rm -rf build .xao_cache

clean-cache:
	@set -u; for d in "$(BUILD_CACHE_DIR)" "$(XAO_CACHE_DIR)"; do \
		if [ -z "$$d" ] || [ "$$d" = "/" ] || [ "$$d" = "$$HOME" ]; then echo "[clean-cache] refusing unsafe cache dir '$$d'" >&2; continue; fi; \
		[ -e "$$d" ] || continue; \
		if [ -L "$$d" ] || [ ! -d "$$d" ]; then echo "[clean-cache] refusing '$$d': not a plain directory" >&2; continue; fi; \
		if [ -f "$$d/.alien-cache-marker" ] && [ ! -L "$$d/.alien-cache-marker" ]; then rm -rf -- "$$d"; echo "[clean-cache] removed $$d"; \
		else echo "[clean-cache] refusing '$$d': no .alien-cache-marker (the Makefile did not create it); remove it manually if it is really a cache" >&2; fi; \
	done

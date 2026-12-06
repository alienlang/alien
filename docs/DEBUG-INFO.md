# Debug Info (`alien -g`): DWARF Lines, CFI & Symbols

`alien -g` (long form `--debug-info`) makes x86-64 Linux output (static ELF, `--out-obj` objects and `--link-*`
builds) debuggable and profilable with standard tools:
`gdb` breaks on `def` lines and unwinds through Alien frames, `addr2line` maps addresses to functions and source
lines, and `perf record --call-graph=dwarf` produces symbolized call chains with per-line attribution. Without `-g`
nothing changes: the compiler output is byte-identical to a build that never heard of `-g`.

```sh
build/alien --file prog.aln --bin prog -g
gdb -batch -ex 'break prog.aln:11' -ex run -ex bt ./prog
addr2line -f -e prog 0x42a99d
perf record -g --call-graph=dwarf ./prog && perf report --sort srcline
```

## Table of Contents

1. [What `-g` Adds](#1-what--g-adds)
2. [Where Source Positions Live Today](#2-where-source-positions-live-today)
3. [Design: Post-Layout Debug Info](#3-design-post-layout-debug-info)
4. [CFI Model for Alien Frames](#4-cfi-model-for-alien-frames)
5. [Relocatable Objects (`--out-obj -g`, `--link-* -g`)](#5-relocatable-objects---out-obj--g---link---g)
6. [Paths & Reproducible Builds (`--debug-prefix-map`)](#6-paths--reproducible-builds---debug-prefix-map)
7. [Zero Cost Without `-g`](#7-zero-cost-without--g)
8. [Tool Results](#8-tool-results)
9. [Scope, Limits & Next Steps](#9-scope-limits--next-steps)

## 1. What `-g` Adds

The loaded image is left exactly as an ordinary build produces it. Only four ELF header fields change (`e_shoff`,
`e_shentsize`, `e_shnum`, `e_shstrndx`), and non-allocated sections are appended after the last loaded byte:

| Section | Contents |
|---|---|
| `.text`, `.data`, `.bss` | Headers over the existing code, data and zero-fill regions (no bytes added). |
| `.debug_info`, `.debug_abbrev` | DWARF 4, two compile units: the program (named after its main source) and `<alien-runtime>`. Each holds one `DW_TAG_subprogram` per function (name, `low_pc`/`high_pc`, and `decl_file`/`decl_line` when known) and covers exactly its functions through `DW_AT_ranges`. |
| `.debug_line` | One DWARF 4 line program per compile unit: a row at every function entry (its definition line) and one sequence per contiguous run of functions. |
| `.debug_ranges`, `.debug_aranges` | Address ranges of each compile unit. |
| `.debug_frame` | One CIE and one FDE per function with instruction-exact CFA rules ([section 4](#4-cfi-model-for-alien-frames)). |
| `.symtab`, `.strtab` | A local `STT_FUNC` symbol with its size for every code label (user functions, lifted lambdas, runtime routines and trampolines). |

Names follow the source: `main`, `geo/area` for a function of `(module geo ...)`, `make-point` / `point-x` for
`struct` functions, `circle` / `circle-p` / `circle-r` / `shape-p` for `(data shape (circle (r i64)))`, the compiler's
`__xat_impl_<trait>_<type>_<method>` helper for a trait impl method, `helper.lambda0` for the first lambda lifted out of
`helper` (like the `foo.part.0` suffixes C compilers give generated pieces of a function), `__air_top_init` for the
top-level init code, and the label names for runtime code (`rt_alloc`, `_start`, `xa_init_program`).

Every user function gets the line of its definition: a `def`, `struct`, `data` or impl method `def` it names
directly, the generic function for a trait specialization (`<fn>__xat_<type>`), the owner for a lifted lambda, and the
last definition when a name is defined twice (the compiler keeps the later one). A function no form names (a `def`
written by a macro, an impl method on a structured type) takes the line of the form that produced it: function ids
follow the order of the expanded top-level definitions, so it lies between its named neighbors, and the first
top-level form between their definitions that is not itself a declaration (the macro call) is its origin (with no
named successor, the first such form after its named predecessor).
Runtime routines are lined to their definitions in `src/xa_air_rt*.aln` and `src/xa_comp_mod.aln`
(`(routine "rt_alloc" ...)`, `(label "_start")`, Typed Alien-S `(def rt_... )`) when the compiler runs from a source
checkout (`<checkout>/build/`), and so are the embedded standard library functions a program pulls in (`pvec-push`,
`get-or`, `xa-std-*`, ...): the runtime compile unit lines them at their `(defun` in `src/xa_stdlib_embed.aln`, under
their source names. A dozen routines built by generator helpers, and all runtime code when the sources are
absent, map to the pseudo file `<alien-runtime>` line 1. Every code byte therefore has a line: `perf` gives up on
source lines for a whole binary after a run of addresses without one.

The compile unit language is `DW_LANG_lo_user` (`0x8000`), so consumers treat Alien as an unknown language (gdb
reports `source language minimal`) instead of applying C or assembler rules. Breakpoints work by `file:line` and by
name: `break c-level`, `break a-level.lambda0`, and `break 'geo/area'` (quote names that contain `/`).

## 2. Where Source Positions Live Today

Nowhere past the reader. The shared reader (`xa-std-parse-lisp`, [`src/xa_stdlib.aln`](../src/xa_stdlib.aln)) turns
source text into plain conses, symbols and literals with no position attached, and every later stage works on those
values:

| Stage | Positions? |
|---|---|
| Reader (`parse-lisp`) | Byte offsets are known while scanning and then dropped. |
| CLI input preparation | The compiled file may be a bundle of imported modules or a macro-expanded copy in a temp directory (`orig-file` keeps the user's path). |
| Macro expansion, module qualification (`m/f`), `struct` expansion, lambda lifting (`xfn_lam_<idx>`) | Forms are rebuilt; cons identity does not survive. |
| AIR-H, AIR-L, register allocation, the x86-64 kit, the streaming assembler | Instructions carry no source reference. |
| Final layout | The label table maps every label (`xfn_<fid>`, `xfn_lam_<idx>`, `rt_*`, jump-table landing labels `xjta_*`/`xjtd_*`) to its address. |

**Cheap now, function level**: the final label table plus the module's function table (`xcmfuns`, name -> fid)
name every function, and the definition line of each top-level form can be recovered from the original source
without the reader's help: `xa-dw-scan-source` ([`src/xa_dwarf.aln`](../src/xa_dwarf.aln)) walks the text with the
reader's lexical rules (whitespace, `;` comments, strings and `|...|` symbols with escapes, `#(`, quote prefixes, a
line-1 shebang) and records the line of every `def`/`def-`/`defun`/`defun-local`, every definition inside a
`(module M ...)` body (as `m/name`), every generated `struct` function, and the first top-level code form (the line
of `__air_top_init`). A lifted lambda takes its owner's line through its closure label (`xclo_lam_f<fid>_<idx>`).

**Statement level needs position threading** through every stage above, which is M1 work:

1. The reader records an offset side table for list forms when `-g` is on (off by default, so ordinary builds keep
   their reader output).
2. Macro expansion and the other form rebuilders copy a source position from the form they replace to the forms
   they produce (an explicit position wrapper the expander strips, since cons identity is lost).
3. AIR-H nodes carry a position attribute; lowering propagates it to AIR-L instructions; the register allocator and
   the x86-64 kit keep it on emitted instructions.
4. The streaming assembler records `(address . position)` when the position changes; the line program then has a
   row per change instead of per function.

## 3. Design: Post-Layout Debug Info

`-g` computes everything after layout from the finished image instead of instrumenting code generation:

1. The CLI calls `xa-compile-air-m4b-elf-dbg`, the twin of `xa-compile-air-m4b-elf-full-prof`, with the same
   flag arguments plus a source description: the compilation directory, the program sources (the original entry
   file and its imports, or the manifest's files) and the runtime sources.
2. The entry flags the module (`:dbg`, slot 23 of the compiler module metadata) and compiles exactly as the
   full-prof entry does. Every M4b x86-64 finisher call site goes through `xa-dwarf-finish-elf`: for a flagged module
   it calls `xa-stream-finish-elf-parts` and returns the packed image together with the final label table and
   layout instead of the image alone.
3. `xa-dwarf-elf-from-capture` flattens the image, groups code labels by address into functions (skipping dot
   labels and the `xjta_`/`xjtd_` jump-table landing labels, which sit inside their function), names and lines them,
   computes CFI by decoding the final code ([section 4](#4-cfi-model-for-alien-frames)), and appends the sections.

This keeps the codegen paths untouched, so the ordinary output cannot drift, and makes the debug info describe the
bytes that actually run (peephole rewrites, shrink-wrapped prologues, tail calls and runtime templates included).

## 4. CFI Model for Alien Frames

Alien x86-64 code (user functions and the runtime alike: both come out of AIR-L, the shared register allocator and
the x86-64 kit) uses `rbp` frames, but not uniformly at instruction granularity:

| Pattern | CFA rule |
|---|---|
| Entry (before any push) | `rsp+8`, return address at `cfa-8`. |
| Stack-limit check `mov %gs:0x1f8,%r11; cmp %r11,%rsp; jbe rt_sb_stack_err`, then `push %rbp; mov %rsp,%rbp` | `rsp+16` after the push (`rbp` saved at `cfa-16`), then `rbp+16`. |
| GC slot pushes (`push $n`, callee-saved pushes, `sub $k,%rsp`) | Unchanged while the CFA is `rbp`-based. |
| Epilogue `mov %rbp,%rsp; pop %rbp` or `leave`, then `ret` or a tail `jmp` | Back to `rsp+8`, `rbp` restored; code after a `ret` or `jmp` resumes with the state of the edges that reach it. |
| Frameless leaves and shrink-wrapped fast paths that compute before building a frame | `rsp+8` throughout the frameless part. |
| Cold trap blocks at a function end that build a frame and call a non-returning error routine, then `pause; jmp back` | The jump back is unreachable; its state never overrides the real one. |
| `rt_tail_guard_ret`, `rt_try_catch` (trampoline continuations entered inside an established frame) | `rbp+16` from the first byte. |
| `export-c` / `ffi-callback` wrappers (`alien_*`, `__alien_cb_*`) and `rt_lib_run_init_on_tc`: C callee-saved pushes, `sub $k,%rsp`, `call rt_lib_enter`, then `mov %rsp,%r10; push $0; mov %rsp,%rbp` with `r10` saved in the frame | `rsp`-based through the prologue, then `rbp+N` (for example `rbp+216`, caller `rbp` at `cfa-24`). Catch handlers entered only through the unwinder take that frame state. |
| Their epilogues `mov -X(%rbp),%r10; mov %r10,%rsp; add $k,%rsp; pop` ... `ret` | The restored depth is recovered from the stack arithmetic on the way to the `ret` (where it must be 8), so the rule stays exact across every `pop`. |
| `_start` | Return address undefined: the outermost frame. |
| Stack switches: `rt_unwind_return` (`and $-16,%rsp`), `rt_clone_thread` (child stack), `rt_sb_longjmp`, `rt_sb_catch` | CFA undefined from the switch on: these frames cannot be unwound through, by design. |

[`src/xa_dwarf_cfi.aln`](../src/xa_dwarf_cfi.aln) derives these rules from the code itself: a table-driven x86-64
length decoder classifies each instruction (push, pop, `rsp`/`rbp` arithmetic and moves, `leave`, `ret`, jumps, calls,
traps), then a forward CFA dataflow per function merges branch states and emits DWARF CFA instructions at every
change. States reached only through a call's fallthrough are weak and never override a real edge. Blocks no edge
reaches (catch handlers entered by the unwinder) take the function's frame state, a weak one when all code after the
first call is weak. When `rsp` is reloaded from another register, a bounded walk over the following paths (internal
jumps followed, both arms of a conditional, calls keeping the depth) recovers the depth from the `ret` or tail jump
each path ends in. Over the whole compiler image (17,005 functions, 3.87 M instructions)
the decoder agrees with `objdump` on every instruction boundary and branch target, the analysis takes about 0.6 s,
and the only functions with an undefined region are `_start` and the four stack-switching routines above.
gdb unwinds from inside an `ffi-callback`'s error handler through the C function that called it, the `export-c`
entry and the C host up to its `main`.

Only `rbp` and the return address are described: the C callee-saved registers the wrappers save (`rbx`,
`r12`..`r15`) have no rules yet, so a debugger shows their current values, not the saved ones, in C frames above an
Alien frame. Unwinding itself is unaffected (every CFA is `rsp`- or `rbp`-based).

AArch64 is not covered yet; its frame record (`stp x29, x30, [sp, #-16]!; mov x29, sp`) and fixed-width encoding
make the same post-layout approach simpler there.

## 5. Relocatable Objects (`--out-obj -g`, `--link-* -g`)

[`src/xa_dwarf_obj.aln`](../src/xa_dwarf_obj.aln) is a post-pass over the finished object that the Alien object
writer produced (its fixed ten-section x86-64 ELF layout), so object code generation is untouched as well:

- **Function model from the object itself**: function symbols of `.text` give the boundaries; `xfn_<fid>` labels are
  named through the `xen_<fid>` name strings in `.data`, lifted lambdas through their `xclo_lam_*` closure labels,
  and the source scanner supplies the lines exactly as for static ELF.
- **Relocations instead of addresses**: the same DWARF sections are emitted with `.text` offsets, plus
  `.rela.debug_info`, `.rela.debug_line`, `.rela.debug_aranges` and `.rela.debug_frame`: `R_X86_64_64` against the
  `.text` section symbol for every address (CU bases, subprogram `low_pc`, line-program `set_address`, aranges
  tuples, FDE initial locations) and `R_X86_64_32` against the debug section symbols for cross-section offsets (the
  abbreviation table, `stmt_list`, `DW_AT_ranges`, the aranges CU offset and each FDE's CIE pointer). Range lists
  stay relative to their CU's relocated base. Relocated fields hold zero and the value lives in the RELA addend, as
  assemblers write it: a linker that adds the field's contents to the addend (the host linker here does, for debug
  sections) then agrees with one that does not.
- **Symbols**: an `STT_FILE` symbol naming the program source comes first (a linker otherwise synthesizes one from
  the temporary object's path), section symbols for the five referenced debug sections follow the
  `.text`/`.data`/`.bss` ones, every existing relocation is renumbered to match, and local `xfn_*` function symbols
  are renamed to their source names so profilers that read `.symtab` show `c-level` rather than `xfn_3`.

`--link-exe`, `--link-shared` and `--link-staticlib` compile through the same object, so the host linker carries the
debug info into the final binary; gdb, addr2line and perf work on it as on a static `-g` build.

## 6. Paths & Reproducible Builds (`--debug-prefix-map`)

Sources are read through their real paths, and the names written into the debug info are:

| Item | Written as |
|---|---|
| Program compile unit: `DW_AT_comp_dir` | The compiler's working directory. |
| Program compile unit: `DW_AT_name` and line-table files | The absolute path of the entry file (not its bundled or macro-expanded temporary copy), its imports, or the manifest's files. |
| Runtime compile unit: files | `src/xa_air_rt*.aln`, `src/xa_comp_mod.aln` and `src/xa_stdlib_embed.aln`, relative to the checkout. |
| Runtime compile unit: `DW_AT_comp_dir` | `.`, or the mapped checkout root when a `--debug-prefix-map` covers it. |
| Object `STT_FILE` symbol | The program's entry file. |

`--debug-prefix-map OLD=NEW` (repeatable, like `-fdebug-prefix-map`) rewrites every written path that is `OLD` or
starts with `OLD/`; the first matching map wins. Because the debug info holds absolute paths, a relative `OLD`
(`build/app`, `.`, `../lib`) is taken relative to the working directory of the build, and `OLD` and the written paths
are compared in lexically normalized form (`.` and `..` segments resolved, no trailing `/`), so
`--debug-prefix-map build/app=.` and `--debug-prefix-map "$PWD/build/app=."` are equivalent. Without a map the program paths are absolute, as with C compilers,
so two checkouts produce different `-g` binaries; with `--debug-prefix-map "$PWD=."` the same source built in
different directories gives byte-identical binaries, objects and `--link-*` outputs (a regression test checks this).
Runtime file names never depend on the checkout location: run the debugger from the checkout root, or point it there
(`directory /path/to/alien` in gdb), or map the root to a fixed location (`--debug-prefix-map /path/to/alien=/usr/src/alien`).

The temporary build directory of `--link-*` builds is never written: the debug info names the entry file and the
object's `STT_FILE` symbol replaces the one a linker would derive from the temporary object (an ordinary
`--link-exe` build without `-g` still gets that linker-derived name).

## 7. Zero Cost Without `-g`

The only changes on the ordinary path are a function call and one metadata slot read at the ELF finisher, and one
option check after an object is written. The
compiler output is byte-identical with and without the `-g` support compiled in: programs built by the previous
compiler and by this one compare equal (`cmp`), the Stage-2 == Stage-3 fixed point holds, and
[`tests/dwarf_debuginfo_test.aln`](../tests/dwarf_debuginfo_test.aln) checks that a `-g` image equals the plain
image of the same program in every loaded byte, and that a `-g` object keeps the plain object's `.text` and `.data`.

## 8. Tool Results

Sample output (absolute paths shortened). gdb, breaking on a `def` line and unwinding through three distinct
Alien functions (`set backtrace past-main on` shows the frames below `main` too):

```
Breakpoint 1, c-level () at prog.aln:2
2	(def c-level (n)
#0  c-level () at prog.aln:2
#1  0x000000000042a196 in b-level () at prog.aln:7
#2  0x000000000042a196 in b-level () at prog.aln:7
#3  0x000000000042a255 in a-level () at prog.aln:12
#4  0x000000000042a255 in a-level () at prog.aln:12
#5  0x000000000042a2f5 in main () at prog.aln:17
#6  0x000000000042a343 in xa_init_program () at src/xa_comp_mod.aln:12791
#7  0x000000000040037f in _start () at src/xa_comp_mod.aln:10247
```

A breakpoint in the runtime shows the Alien-S source of the routine:

```
Breakpoint 1, rt_alloc () at src/xa_air_rt_core.aln:535
535	    (routine "rt_alloc" ((nbytes i64)) -> (i64)
#1  0x000000000042500c in rt_intern_buf_miss () at src/xa_air_rt_w2_par_lock.aln:279
```

addr2line:

```
$ addr2line -f -e prog 0x42a080 0x42a1b0
fib
prog.aln:1
main
prog.aln:6
```

perf on `bench/mini_alien.aln parse-audit` with `--call-graph=dwarf`: chains are symbolized through Alien frames
(`bm-count-list` recursion -> `bm-audit-scan-top` -> `bm-cmd-parse-audit` -> `_start`), and `perf report --sort
srcline` (default addr2line style) attributes samples to source lines:

```
    22.25%  mini_alien.aln:298
    11.83%  mini_alien.aln:518
     9.30%  mini_alien.aln:174
     8.59%  mini_alien.aln:446
     6.90%  xa_air_rt_w1_data_bytes.aln:516
     5.49%  xa_air_rt_w1_data_hamt_a.aln:1823
```

`perf annotate` shows the disassembly of each symbol; until statement-level lines land it carries one source line
per function.

gdb stopped in the error path of an `ffi-callback` inside a `--lib --link-shared -g` library loaded by a C host:

```
#0  rt_ffi_set_last_err_val () at src/xa_air_rt_pal_ffi.aln:265
#1  __alien_cb_0_cb_body () at <alien-runtime>:1
#2  c_apply (f=0x7ffff7f84c2d <__alien_cb_0_cb_body>, x=0) at cb_host.c:4
#3  run-cb () at cb.aln:4
#4  alien_run_cb () at <alien-runtime>:1
#5  mid (v=0) at cb_host.c:5
#6  main () at cb_host.c:9
```

`readelf --debug-dump=info,line,frames,aranges` decodes every section without warnings, and `llvm-dwarfdump --verify`
reports no errors on static `-g` binaries (the compiler itself included), objects, `--link-exe` executables and
`--link-shared` libraries; the regression test runs both when they are installed.

## 9. Scope, Limits & Next Steps

- **Covered**: x86-64 Linux static ELF from the M4b pipeline (`-O1`, `-O2`, `--caps`, `--check-contracts`,
  `--trace`, `--no-shake`, `--profile`, `--run`), x86-64 Linux objects and `--link-*` builds, single files with
  imports, and manifests.
- **Rejected with a clear message**: `--target` other than `x86-64-linux`, `--acr`, `--xao-cache` / `--auto-xao`, and
  `-g` in any mode that builds nothing (`--render`, `--lean`, `--verify`, `--verify-native`, `--emit-air`, `--fmt`,
  `--expand-macros`, `--jit-aln`, `--compile-daemon`, `--daemon-*`, `--eval-fast`). The `--fast` daemon is skipped
  (a cold compile serves `-g`).
- **Function-level lines only**; no variables, types or `DW_AT_frame_base` yet.
- No rules for the C callee-saved registers the FFI wrappers save ([section 4](#4-cfi-model-for-alien-frames)).
- In a `--link-exe` build whose program defines `main`, both that function and the C entry the link adds are named
  `main` (in `.symtab` and in the debug info), so `break main` stops at both.
- **Next**: statement-level lines ([section 2](#2-where-source-positions-live-today)), AArch64 CFI (static ELF and
  objects), and `DW_TAG_variable` for parameters once the register allocator can report locations.

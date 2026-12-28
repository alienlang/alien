# Typed Alien-S Struct-Array Verifier: Abstract Domain

This is the specification that the MIR pass in `tools/ir_verify/` follows for array fields, struct pointers, pointer
tables, and extern objects (obligations A1 to A5 of the
[S3-8 design](alien-s-phase3-s3-8-os-unlockers.md#10-verifier-proof-obligations)). A change to the pass
that this page does not explain is a bug in one of the two.

## At a Glance

- **One domain, one transfer function.** A callee is analyzed with the same rules as its caller. There is no separate
  call-summary analysis.
- **Default rule:** an instruction or call the pass does not understand removes facts. It never adds one.
- **Provenance rule:** a value that may hold a tracked pointer never becomes a plain integer, in a general register, an
  FP/SIMD register, or a stack slot.

## Values

Every general register and every 8-byte stack slot at a known offset holds one value:

- **Number** `(form, taint)`. The machine word equals `form` modulo `2^64`.
  - A form is `k + c1*s1 + ... + cn*sn` over symbols, or unknown.
  - Taint `0` means the word is not derived from a tracked pointer. Taint `1` (soft) is the result of an external leaf
    that received a tracked pointer. Taint `2` (hard) may be a tracked pointer.
  - Each taint has a reason. Four reasons name everything that contributed, and other rules rely on that, so any other
    tainted input replaces them: an entry register (`entry-register`), what register 0 held on entry (`entry-r0`), the
    low bits of a pointer, and system registers (`system-register`).
  - A register counts as untouched only while it holds its own entry value. A copy in another register has the reason
    `entry-register` too, but it's an ordinary hard-tainted value.
  - A number with taint `0` and the reason `frame-ret` may be a stack address that code outside the module returned or
    stored. It is an ordinary number, except when it is passed on (see [Calls](#calls)).
- **Pointer** `(object, form)`. The machine word equals the object's base plus `form` modulo `2^64`. Objects are:
  - a struct parameter with a constant size;
  - a slice whose size is a length symbol;
  - a labelled object (pointer table, extern object, static), where a zero-size linker symbol has no size of its own;
  - the current stack frame, based at the stack pointer on entry.

A symbol is one unknown signed 64-bit integer. It keeps its value for as long as any state mentions it, so writing a
register never invalidates a fact.

## Facts

- **Bounds:** `lo <= s <= hi` for one symbol.
- **Relations:** `form >= 0` over the mathematical integers, for two or more symbols.
- **Wrap links:** `t = form (mod 2^64)`. A signed comparison needs the signed value of a register. When its form may
  leave the signed range, the register gets a new symbol `t` and this link. If later bounds leave only one possible
  multiple of `2^64`, the link becomes an equality.
- **Operation links:** `t` is the result of one mask, shift, or extension of a form. The same operation on an equal form
  finds `t` again, and a right shift that is later proven small bounds its input.
- **Conditions:** the flags, and each boolean made from them, remember the compared forms rather than register names. A
  record claims only the flags the instruction defines: `bsf` and `bsr` define the zero flag, and AArch64 `tst` clears the
  carry that a comparison with zero sets. An x86-64 shift by zero defines none, so the older record stays.
- **Object facts:** a struct pointer is known non-null, and one linker symbol is known not to be below another.
- **State flags:** an FP/SIMD register or a stack byte that no slot describes may be tainted, or a frame address may have
  reached untracked memory. Passing a tracked pointer to other code or storing a soft-tainted number sets the first one.
  Three more say that unknown stack bytes, untracked memory, or an FP/SIMD register may hold a `frame-ret` number.

A form with a bound of its own is not a signed number: `x + 31` may exceed `2^63 - 1` and then names a negative word. Every
rule that needs the sign or order of a word first proves that its form stays in the signed range.

A proof of `e >= 0` uses the bounds and adds nonnegative multiples of relations. The search depth and the size of the
forms it visits are limited. Failing to find a proof rejects the program. A join asks for hundreds of bounds of the same two
states, so it indexes their relations by symbol and remembers the bound of every form that it has searched. That changes the
time, not the rules. The index has an entry for every pair of symbols in a relation, so a state with a relation of more than 16
symbols, such as a compared sum of many bytes, is searched without it.

## What Instructions Do

- **Create facts:** only a comparison followed by a branch or select, a test of high bits, a masked, shifted, or extended
  result, a bitwise `and`, `or`, or `xor` of nonnegative numbers, a product of bounded numbers, the high half of a product
  with a constant, a division by a positive number, a bit count, a zero- or sign-extending load, and a constant. An
  unsigned comparison bounds its left side only when its right side is known to be nonnegative.
- **Copy values:** moves, exact 8-byte spills and reloads, `push`, `pop`, and pair forms.
- **Do arithmetic:** addition, subtraction, negation, and multiplication or left shift by a constant are exact on forms
  modulo `2^64`. They need no overflow check, because only a comparison or a memory access reads a form as an integer.
- **Combine pointers:** pointer plus number stays in the object. The difference of two pointers into the same object is
  a number. Anything else computed from a tracked pointer is a hard-tainted number.
- **Clear taint:** only one rule does. The low bits of a pointer (a mask below 4096) are no address, so once proven to be
  zero they are the constant zero. A merged value proven to be zero stays tainted, because it could be a null pointer.
- **Select:** a conditional move splits the state on its condition, sets the register on each side, and joins. This is
  also what makes a scan for the lowest set bit safe: a zero source keeps the old destination, and that value stays in
  the join.
- **Test a difference:** the sign of a subtraction is the sign of its result, for two addresses as well. So a `link-range`
  length is nonnegative after the `js` that follows its subtraction.
- **Use the stack pointer (AArch64):** register 31 is the stack pointer in `mov`, `cmp-sp`, the immediate and extended forms of
  `add` and `sub`, and as a memory base. A logical immediate reads register 31 as zero, as in `orr d, xzr, k`, which loads a
  constant, but writes the stack pointer. `adr-lbl` with destination 31 writes the stack pointer as well, because its second
  instruction is an immediate `add`. It is rejected, and so is any other instruction that may name the stack pointer. Elsewhere
  31 reads as zero, and as a shift, rotation, or length it is just a number. The static-data pass uses the same operand table, and
  also rejects the logical immediates.
- **Weaken stack slots:** a store that is not an exact 8-byte store removes what it may overlap. An overlapped slot that
  may have held a tracked pointer becomes a hard-tainted number. A read-modify-write such as `add [b + i], r` also taints what it
  writes, because a carry crosses slots, and at a variable offset it may not reach a slot that may hold a tracked pointer.
- **Find stack bytes:** a stack address whose form may leave the signed range wraps around and may name any slot. A stack
  address moved by a tainted number is marked, and using it needs a proven range within 16 MiB. The same goes for a stack
  address that a helper got as a struct or slice and returned with an offset that is not known to be clean.
- **Destroy facts:** an unknown instruction hard-taints every register and slot.
- **Name a labelled object:** only a plain address load (`lea` or `adr`) may name an extern object or a pointer table. Any
  other instruction with such a label in any operand is rejected.
- **Write a system register or port:** `msr`, `mov cr, r`, `wrmsr`, `wrgsbase`, `ltr`, and `out` reject a tracked pointer, a
  stack address, and a hard-tainted number. Nothing says which later read returns the value. One exception: a number that
  came only from system registers may go back to one, as in `cr4 = cr4 | bit`, because the next read is hard-tainted again.
  It may not go to a port, because what `in` returns is a plain number.
- **Read a port:** `in` gives a plain number, but the 8- and 16-bit forms keep the upper bits of `rax` and its taint. So
  they read `rax`, and a helper that starts with one gets the taint of its caller's `rax`.
- **Read a system register:** what `mrs`, `mov r, cr`, `rdmsr`, `rdgsbase`, or `str` returns is hard-tainted, because code
  outside the module may have put the address of an object there. So it's no address, and it can't be stored outside the
  frame, from where it would come back clean. It may be compared, returned, or used as a checked index.
- **String instructions:** `rep movs` and `rep stos` move their pointers by the count, so a count that is a tracked pointer or
  hard-tainted is rejected, and a soft taint passes to the moved pointers. A stack address moved by a tainted number needs a
  proven range here too.
- **Load a descriptor table register:** `lidt` and `lgdt` are 10-byte loads whose bytes go to a system register. So no stack
  slot that overlaps them may hold a tracked pointer, a stack address, or a hard-tainted number, except one that came only
  from system registers. If the address is a clean number and a frame address escaped, that holds for every slot.
- **Load and store MXCSR:** `stmxcsr` stores a plain number. So `ldmxcsr` is checked like `lidt`, with 4 bytes, but may not load
  a system register's value either.

## Memory Accesses

- **Base is a clean number:** the access is outside this pass. If a frame address escaped, a store removes every slot,
  a load is hard-tainted while any slot may hold a tracked pointer, and a memory form the pass doesn't model is rejected.
- **Base or index is tainted:** a tainted base is rejected. A tainted index is accepted only on a tracked object with a
  proven bound.
- **Base is an object:** `0 <= form` and `form + width <= size` must be proven, along with write permission, and
  non-null for a struct.
- **Array rows:** an access with a variable offset into a struct needs a declared row that contains it. For a slice, a
  row is needed when the proof relies on the constant range of an index rather than on a comparison with the length.
- **Storing** a pointer or a hard-tainted number outside the frame is rejected. A soft-tainted number may be stored.

An AArch64 or x86-64 atomic is a load, a store, or both. A compare-and-swap that succeeds leaves the compare register as it was,
so its result keeps the taint of that register. An atomics hook is checked as the access it stands for, with its
own width.

## Joins and Loops

At a label, each register and slot keeps its form when both sides agree. Otherwise it gets a symbol named after the label
and the register.

- **Coupled variables:** if one variable always moves by a fixed multiple of another, it stays a form over that other
  variable. The simplest movement names the shared symbol. Where two forms differ, a symbol with one possible value counts
  as that value; elsewhere it stays a symbol, because it says which other values are equal.
- **Dead symbols:** before a symbol that no register or slot uses is dropped, each relation that bounds it from below is
  added to each that bounds it from above, so `x <= s` and `s <= y` still give `x <= y`.
- **Bounds that follow from a dead symbol:** a comparison bounds only the symbol that it names. If `s = n` and `s >= 176`, then
  `n` has no bound of its own, and dropping `s` would lose the fact. So a join also states the bounds that each live symbol gets
  from its relations. This happens when a helper loads something into the register that held the length of its slice. Once a label
  is widened, no bound is added.
- **Relations:** each candidate relation is evaluated on both sides, and the weaker constant is kept. A candidate can come
  from anywhere because it is always proven on both sides.
- **Provenance:** a pointer that meets a number or a pointer into another object becomes a hard-tainted number. Taint is
  the larger of the two. A tainted slot that only the arriving state has is new to the label, so the label runs again.
- **Loops:** after four visits to a loop head, a changed bound of a join symbol or relation constant moves to the next
  constant used in the function or passed to it in a register, and is dropped when there is none. After twelve visits to a
  loop head, or 24 to any label, every other changed bound does too. No relation is added after six visits, so the analysis
  ends.
- **Narrowing:** the states found this way are safe but may be too wide. One more pass recomputes each label from them
  without widening, and the final pass checks every access and call on the result. If a check fails, both passes run once
  more.
- **Nested loops:** an inner loop first seen with early states of its outer loop can keep a bound that nothing inside it
  lowers again. If a check still fails, inner loops start over from the solved states of the outermost loop level, then of
  the two outermost. Any starting states are sound, because the result must still hold everywhere.
- **Order:** labels are processed in program order without duplicates. Running out of budget rejects the program.

## Calls

- **Callee with a header:** the callee is analyzed once from its header. Each caller proves the header instead:
  - a struct argument is the same struct at offset zero, with the needed permission;
  - a slice argument satisfies `0 <= offset` and `offset + length <= size`, with length read as a signed number;
  - its length is also proven nonnegative, or is the whole length of the caller's own slice, which that function's caller
    proved. The callee may pass the slice to an external leaf, which could read the length as unsigned;
  - a stack-frame slice has a length proven nonnegative and covers no slot that may hold a tracked pointer. If it reaches
    into the caller's frame, that caller treats its own slots as written. The callee sees the slice as an object of its own,
    so any other address of the same frame, in a register or on the stack, is a hard-tainted number there. Otherwise a pointer
    stored through one address could come back through the other as a plain number.
- **Callee without a header:** when a tracked pointer, a tainted value, or a frame address can reach it, it is analyzed in
  the caller's state. Its registers, stack frame, FP registers, stores, and external calls then follow the normal rules.
  - This covers every register the callee reads, not only the argument registers. System calls read all of theirs.
  - Nearly every callee reads the callee-saved registers just to save them, so those alone don't start a new analysis. The
    callee's own analysis already treats them as hard-tainted, and if that fails, it runs again in the caller's state.
  - The failure is part of the callee's result, however many calls lie between: a function that calls failed code with nothing
    tainted verifies, but each of its callers with a tainted callee-saved register analyzes the whole chain again.
- **Effects of a callee:** reading stack bytes it never wrote, reading or writing its caller's frame, reading an FP/SIMD
  register, and accessing memory through a plain address. They count on every path, also on one that ends in a trap.
- **Jump tables:** an indirect jump (`jmp r`, `br`) is rejected in every function of a checked module, because the code behind it
  would never be analyzed. The compiler emits none here.
- **Dead stack:** slots below the stack pointer keep their provenance after a call. A callee that reads stack memory it
  never wrote is analyzed in the caller's state when such a slot exists.
- **Return:** exit values are rewritten in the caller's symbols. A caller keeps its own facts, because symbols do not
  change. The reason `entry-register` holds in the caller only for a register that comes back unchanged: anything computed from one
  may hold bits of an address that the caller itself put there.
- **Recursion:** a recursive call starts from "does not return" and repeats until the exit state is stable.
- **Which functions must verify:** every function with a header, an array row, a tracked label, or a system-register read,
  and every caller of a function that may leave a label address or any tainted value, hard or soft, in a register or on
  the stack. A callee that was not verified yet, in a call cycle, counts as one that may. The compiler writes a header row
  for each slice of a function that has a row, a struct, a label, or a system-register read, or calls one with such a read.
- **Which functions are analyzed:** those that must verify, and everything they call, callees first. The rest of the module is
  skipped, because no result of its analysis would be used. So one function with an array field doesn't make the whole module slow.
- **External leaf:** an extern object, pointer table, or `link-range` may go only to an argument authorized by the `:bM`
  mask on the verifier's command line, with its length in the next register and proven in range. A slice whose address is in
  the last argument register and whose length is on the stack is rejected. A `:borrowed` struct pointer (`:pN`, or a borrowed
  last argument) is one word with no length, so it can't be split. It must be a whole struct that this function got, or a
  number that no tracked pointer reached. An object, slice, or stack address is rejected there. The leaf owns the stack words
  that carry its declared arguments, so nothing is known about them after the call. If any tracked pointer
  is passed, every caller-saved register and the FP/SIMD file become soft-tainted. If a stack address is passed, they and the
  stack bytes it may write are `frame-ret`.
- **Statics around an external leaf:** the static-data pass uses the same argument counts. A leaf with a declared count reads its
  argument registers and stack arguments, and no other register or slot. So a static address that is left in another register or
  is spilled above the arguments isn't passed. The register stays tainted after the call, and the public leaf must still clear it
  before it returns. A static address in an argument is rejected unless the argument is a `:borrowed` slice. For a leaf without a
  declared count, or one that isn't listed, every caller-saved register and every slot counts as an argument.
- **A returned stack address:** once a stack address has left the frame, an argument that is `frame-ret` or soft-tainted, and not
  proven within 4096 of zero, may name any slot. An external leaf, the kernel, or a slice or struct parameter that gets it may
  write every slot. It may not be passed as a slice or struct while a slot may hold a tracked pointer.
- **A stack address that is kept:** code outside the module may keep a stack address that has left the frame. So from then on every
  external leaf, system call, or firmware call may write every slot, whatever its arguments are. A helper that makes such a
  call, or that passes an unknown number to a slice or struct parameter, tells its callers. A helper with a header sees a
  slice of its caller's stack as an object of its own, so it also reports which of its arguments it handed to an external leaf,
  with or without authorization. The caller then treats its stack as if it had made that call itself. The address may also come
  back from plain memory.
- **System, hypervisor, and firmware calls** (`syscall`, `svc`, `hvc`, `smc`): the called code checks neither bounds nor write
  permission, so a struct pointer, slice, static, pointer table, or extern object is rejected as an argument. Stack memory
  is allowed, and the first call that gets some may write any of it from the lowest frame address among its arguments upward, in
  callers' frames too, like an external leaf. Later calls may write every slot. A hard-tainted argument that is not an untouched entry register is rejected, and so is
  a stack address that a tainted number may have moved out of range. After a tainted argument, FP/SIMD registers and
  unwritten stack bytes count as soft-tainted too. A firmware call also changes `x0` to `x17`.
- **Register 0 after an external leaf:** only a leaf declared to return an integer replaces it. After a leaf with an FP
  result, a leaf that isn't declared, or an atomic store or fence hook, it keeps its old taint like any other register.

## How the Rules Are Tested

- `alien-ir-verify --fs-array-fuzz <seed>:<count>` runs two generators, and `--selftest` runs 2,000 seeds of each:
  - Random modules with calls, system and firmware calls, loops, spills, moves through FP and system registers and I/O
    ports, string instructions, descriptor loads, atomics, read-modify-writes, arithmetic on the stack pointer, repeated
    constants, jump tables, stack addresses that outside code keeps, also after a helper handed them out as a slice, paths that trap, labelled objects, labels in the wrong instruction, and slices passed on with a changed length. In half of them
    most functions lack a header, and calls, labels, and the callee-saved register are frequent. One in 20 is a chain in which one
    function puts a pointer in that register and another, up to two calls away, uses it. Every function of an accepted module runs in an interpreter that tracks which pointer
    each word came from, in memory and in system registers. A system register that the run did not write may hold the
    address of an object.
  - Random straight-line code, run in the transfer functions and in the interpreter side by side. After each instruction,
    every form, bound, relation, and link must hold for the concrete values.
- `--selftest` also runs `tests/ir_verify/xa_irv_tests_fs_array.aln`: helpers that reuse the register of a slice length, with
  their unchecked variants, which functions of a module are analyzed, modules at the limit on calling contexts, and random states
  on which the bound searches must agree with a direct one and with known values.
- `alien_s_s3_struct_array_flow_test.aln` holds forged MIR with exact diagnostics, the same shapes with the missing check
  present, and valid sources.
- `alien_s_s3_struct_array_fuzz_test.aln` generates valid sources, which must compile, verify, and run on both targets at
  `-O1`, `-O2`, and `-Os`.

## Limits

- On AArch64 at `-Os`, the compiler may merge the ends of two branches. If they load from a struct pointer and from a slice, one
  load then serves both, its address is a merge of two objects, and the module is rejected (`merge`). Load both values before the
  branch, or build that module with `-O1` or `-O2`.
- In a `local-buf`, an array field needs a constant struct offset, as a `slice-sub` does. The stack checks also reject an
  indexed 2-byte store on x86-64, with `field-at-put!` as with `put-u16!`, and one of a signed 1-, 2-, or 4-byte element on AArch64
  above `-O1`.
- A recursive function with a `(ptr S)` parameter (`--allow-bounded-recursion`) is rejected. Each level leaves copies of saved registers
  deeper on the stack, so the exit state never repeats. For the same reason calling contexts may nest at most 64 deep.
  At most 4,096 of them may be built from the states of callers. The default entry that each function has does not count.
- After an external leaf or the kernel got a stack address, a number that it returned may not be passed to a slice parameter while a
  tracked pointer is spilled. Compare it with a small bound first. After that, any call out of the module forgets the spilled values,
  but the stack checks already keep valid sources from passing on the address of a `local-buf`.
- The bound search is not complete, so a valid program can be rejected when a bound needs a longer argument than the
  search follows. The usual remedy is to compare the index with the length directly.
- In a module that uses these features, a value read from a system register, such as a fault address or a timestamp, can't be
  stored in memory outside the frame or passed to an external leaf. Return it, or put that code in another module. On
  AArch64 this covers `FPCR` and `FPSR`, so `a64-fpsimd-save!` always needs another module, and `fp-env-enter!` a stack buffer.
- Windows x64 objects have no rules of this page. The compiler rejects the forms that need them, and the Windows verifier
  rejects their metadata, `(s3-8a-pp ...)` headers, labels, and signature kinds. Its other passes still run on every Windows dump.
- FPU state and floating-point environments can be saved in an array field of a slice, but not in a field of a `(ptr S)`
  parameter or in an extern object, because the save-area checks don't know the size of those.

## Trusted Boundary

- An external leaf follows the C calling convention and has the argument count on the command line. It reads no other register, and
  a number that it finds there is not an argument. `build/alien` takes missing counts from the source, and `xa_leafsig_*` symbols
  check the signature at link time.
- An external leaf reads and writes only its arguments' memory, and stack memory whose address it or other code outside the
  module got before. It does not keep a tracked pointer.
- A MIR dump cannot authenticate itself. A leaf stripped of its header, metadata, and checks looks like an ordinary
  integer leaf. `xa_leafsig_*` and `xa_dsig_*` symbols bind types when objects are linked, and no verifier code reads
  `xa_leafsig_*`.

// [Alien pure view (go) | 19 fns, 0 structs | 0 effectful]
package alien

// Return the byte size of the suspended context frame saved on the stack by rt_acr_ctx_switch.
func xaAcrX64FrameBytes() any {
	return 56
}

// Return the total byte size reserved below stack_top for a fresh synthesized context frame.
func xaAcrX64InitFrameBytes() any {
	return 72
}

// Return the byte offset of saved r15 from saved_rsp.
func xaAcrX64SavedR15Off() any {
	return 0
}

// Return the byte offset of saved r14 from saved_rsp.
func xaAcrX64SavedR14Off() any {
	return 8
}

// Return the byte offset of saved r13 (heap-limit) from saved_rsp.
func xaAcrX64SavedR13Off() any {
	return 16
}

// Return the byte offset of saved r12 (heap-ptr) from saved_rsp.
func xaAcrX64SavedR12Off() any {
	return 24
}

// Return the byte offset of saved rbx from saved_rsp.
func xaAcrX64SavedRbxOff() any {
	return 32
}

// Return the byte offset of saved rbp from saved_rsp.
func xaAcrX64SavedRbpOff() any {
	return 40
}

// Return the byte offset of saved rip from saved_rsp.
func xaAcrX64SavedRipOff() any {
	return 48
}

// Return the canonical Alien tagged nil value (7) seeded into fresh context root registers.
func xaAcrX64NilVal() any {
	return 7
}

// Return the Linux x86-64 SYS_arch_prctl syscall number (158).
func xaAcrX64SysArchPrctl() any {
	return 158
}

// Return the Linux x86-64 ARCH_SET_GS subcode (0x1001 = 4097).
func xaAcrX64ArchSetGs() any {
	return 4097
}

// Return the deterministic process exit code (125) on rt_acr_ctx_switch contract or ARCH_SET_GS failure.
func xaAcrX64FailExitCode() any {
	return 125
}

// Return the deterministic process exit code (124) if a green context entry function illegally returns.
func xaAcrX64TrampExitCode() any {
	return 124
}

// Return the 5-byte machine encoding of `wrgsbase rdx` (F3 48 0F AE DA).
// local
func xaAcrX64WrgsbaseRdxBytes() any {
	return bytesConcat([]any{bytesByte(243), bytesByte(72), bytesByte(15), bytesByte(174), bytesByte(218)})
}

// Emit forward normalized Alien x86-64 assembler IR for rt_acr_ctx_switch(rdi=out_sp_ptr, rsi=in_sp, rdx=in_tc).
func xaAcrX64SwitchIr() any {
	return reverse(
		xaAsm(
			nil,
			label("rt_acr_ctx_switch"),
			testRr(7, 7),
			jcc("e", "rt_acr_ctx_switch.fail"),
			testRr(2, 2),
			jcc("e", "rt_acr_ctx_switch.fail"),
			movRr(0, 7),
			orRr(0, 2),
			testRi(0, 7),
			jcc("ne", "rt_acr_ctx_switch.fail"),
			leaRm(0, 6, -8),
			leaRm(8, 4, -8),
			orRr(0, 8),
			testRi(0, 15),
			jcc("ne", "rt_acr_ctx_switch.fail"),
			push(5),
			push(3),
			push(12),
			push(13),
			push(14),
			push(15),
			movMr(7, 0, 4),
			movRrip(11, "acr_use_fsgsbase"),
			testRr(11, 11),
			jcc("e", "rt_acr_ctx_switch.prctl"),
			ascii(xaAcrX64WrgsbaseRdxBytes()),
			label("rt_acr_ctx_switch.gs_done"),
			movRr(4, 6),
			pop(15),
			pop(14),
			pop(13),
			pop(12),
			pop(3),
			pop(5),
			ret(),
			label("rt_acr_ctx_switch.prctl"),
			movRr(9, 6),
			movRi(0, 158),
			movRi(7, 4097),
			movRr(6, 2),
			syscall(),
			testRr(0, 0),
			jcc("ne", "rt_acr_ctx_switch.fail"),
			movRr(6, 9),
			jmp("rt_acr_ctx_switch.gs_done"),
			label("rt_acr_ctx_switch.fail"),
			movRi(0, 231),
			movRi(7, 125),
			syscall(),
			jmp("rt_acr_ctx_switch.fail"),
		),
	)
}

// Emit forward normalized x86-64 IR for the tc-r15 rt_acr_ctx_switch (x86-64 Android): the same contract checks and
// saved frame, but the incoming TC is installed by `mov r15, rdx` after the callee-save restore instead of a GS base
// write, so it never executes wrgsbase, arch_prctl or any %gs access (Bionic owns the thread's TLS).
func xaAcrX64SwitchIrR15() any {
	return reverse(
		xaAsm(
			nil,
			label("rt_acr_ctx_switch"),
			testRr(7, 7),
			jcc("e", "rt_acr_ctx_switch.fail"),
			testRr(2, 2),
			jcc("e", "rt_acr_ctx_switch.fail"),
			movRr(0, 7),
			orRr(0, 2),
			testRi(0, 7),
			jcc("ne", "rt_acr_ctx_switch.fail"),
			leaRm(0, 6, -8),
			leaRm(8, 4, -8),
			orRr(0, 8),
			testRi(0, 15),
			jcc("ne", "rt_acr_ctx_switch.fail"),
			push(5),
			push(3),
			push(12),
			push(13),
			push(14),
			push(15),
			movMr(7, 0, 4),
			movRr(4, 6),
			pop(15),
			pop(14),
			pop(13),
			pop(12),
			pop(3),
			pop(5),
			movRr(15, 2),
			ret(),
			label("rt_acr_ctx_switch.fail"),
			movRi(0, 231),
			movRi(7, 125),
			syscall(),
			jmp("rt_acr_ctx_switch.fail"),
		),
	)
}

// Emit forward normalized x86-64 IR for rt_acr_ctx_trampoline, which invokes a fresh context entry_fn
// with SysV 16-byte stack alignment and fail-stops deterministically if entry_fn ever returns.
func xaAcrX64TrampolineIr() any {
	return reverse(
		xaAsm(
			nil,
			label("rt_acr_ctx_trampoline"),
			movRm(0, 4, 8),
			testRr(0, 0),
			jcc("e", "rt_acr_ctx_trampoline.trap"),
			callR(0),
			label("rt_acr_ctx_trampoline.trap"),
			movRi(0, 231),
			movRi(7, 124),
			syscall(),
			jmp("rt_acr_ctx_trampoline.trap"),
		),
	)
}

// Emit forward normalized x86-64 IR for rt_acr_ctx_init_frame(rdi=stack_top, rsi=entry_fn, rdx=hp, rcx=hl)
// returning saved_rsp (stack_top - 72, 8 mod 16) in rax, or fail-stopping with exit code 125 on bad inputs.
func xaAcrX64InitFrameIr() any {
	return reverse(
		xaAsm(
			nil,
			label("rt_acr_ctx_init_frame"),
			testRr(7, 7),
			jcc("e", "rt_acr_ctx_init_frame.fail"),
			testRi(7, 15),
			jcc("ne", "rt_acr_ctx_init_frame.fail"),
			testRr(6, 6),
			jcc("e", "rt_acr_ctx_init_frame.fail"),
			movMr(7, -8, 6),
			movRi(8, 0),
			movMr(7, -16, 8),
			leaRip(9, "rt_acr_ctx_trampoline"),
			movMr(7, -24, 9),
			movMr(7, -32, 8),
			movRi(10, 7),
			movMr(7, -40, 10),
			movMr(7, -48, 2),
			movMr(7, -56, 1),
			movMr(7, -64, 10),
			movMr(7, -72, 10),
			leaRm(0, 7, -72),
			ret(),
			label("rt_acr_ctx_init_frame.fail"),
			movRi(0, 231),
			movRi(7, 125),
			syscall(),
			jmp("rt_acr_ctx_init_frame.fail"),
		),
	)
}


/* examples/alien_os/unified_a64/user_a64_start.S -- Freestanding EL0 domain startup trampoline.
 * Advertises AOS_HW_FP = 0 in X3 per CAPSTONE-A64-V1 (CPACR_EL1.FPEN = 0b00). */
.section .text.start, "ax", @progbits
.globl _start
.extern main

_start:
  mov   x3, #0   /* AOS_HW_FP = 0 */
  bl    main
  /* Exit cleanly via SVC #0 if main returns */
  mov   x8, #0
  svc   #0
1:
  b     1b

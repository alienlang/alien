/* EL0 entry ABI; see docs/alien-s.md for the Typed Alien-S floor.
 * The service loop exits through user_a64_exit.als and never returns. */
.section .text.start, "ax", @progbits
.globl _start
_start:
  mov x3, #0  /* AOS_HW_FP = 0 */
  b   main

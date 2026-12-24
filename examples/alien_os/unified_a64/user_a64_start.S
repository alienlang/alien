/* EL0 entry ABI: no Typed Alien-S extern-leaf or fixed X3 binding yet.
 * The service loop exits through user_a64_exit.aln and never returns. */
.section .text.start, "ax", @progbits
.globl _start
_start:
  mov x3, #0  /* AOS_HW_FP = 0 */
  b   main

/* Assembly of the K4 guest that belongs to its Typed Alien-S modules (kvm_guest_{user,run,mem,main}.aln): the Ring-3
 * entry stub and probe instructions, the loop that runs supervisor steps, and the table of image addresses. This file
 * has no C code. kvm_guest.S holds the entry point, the SYSCALL path and the exception stubs. kvm_build.aln defines the
 * K4_* constants of both files from the table in kvm_abi.aln. */

#define STR(x) #x
#define VALUE(x) STR(x)
#define CONST(name) ".set " #name ", " VALUE(name) "\n"

/* Constants of kvm_abi.aln for the assembly below. */
__asm__(CONST(K4_PAGE) CONST(K4_RAM) CONST(K4_GDT) CONST(K4_DOMAIN_PAGES) CONST(K4_USER_BASE_PFN)
        CONST(K4_USER_STACK_PFN)

/* Ring-3 code, mapped alone at K4_USER_BASE. No reference to supervisor text or data is allowed. The entry stub hands
 * the private pages to k4_user_main (kvm_guest_user.aln) and executes the probe instruction that it asks for. */
".pushsection .k4_user.start,\"ax\",@progbits\n"
".global k4_user_start\n"
".type k4_user_start,@function\n"
"k4_user_start:\n"
"    movabs $((K4_USER_BASE_PFN + 1) << 12), %rdi\n"
"    mov $K4_PAGE, %esi\n"
"    lea K4_PAGE(%rdi), %rdx\n"
"    mov %esi, %ecx\n"
"    push %rax\n"                        /* align the stack; the frames stay above the visit counter at 4032 */
"    call k4_user_main\n"
"    test %eax, %eax\n"
"    jnz .Luser_probe\n"
".Luser_leave: syscall\n"
"k4_user_after_syscall: ud2\n"
".Luser_probe:\n"
"    mov $K4_GDT, %ecx\n"                /* supervisor-only page of the shared identity map */
"    cmp $3, %eax\n    je k4_user_ud2\n"
"    cmp $4, %eax\n    je k4_user_load\n"
"    cmp $12, %eax\n    je .Luser_sgdt\n"
"    cmp $10, %eax\n    jne 1f\n"
"    pushfq\n"                           /* incoming AC|DF, which SYSRETQ must have cleared, into the message value */
"    pop %rdx\n"
"    and $0x40400, %edx\n"
"    movabs $((K4_USER_BASE_PFN + 1) << 12), %rdi\n"
"    mov %rdx, 96(%rdi)\n"               /* K4User value */
"1:  pushfq\n"                           /* adversarial AC=1 and DF=1 before SYSCALL, #UD or #PF */
"    orq $0x40400, (%rsp)\n"
"    popfq\n"
"    cmp $11, %eax\n    je k4_user_flag_load\n"
"    cmp $10, %eax\n    jne k4_user_df_ud2\n"
"    syscall\n"
"k4_user_after_flag_syscall: ud2\n"
"k4_user_ud2: ud2\n"
"k4_user_df_ud2: ud2\n"
"k4_user_load: mov (%rcx), %rax\n"
"k4_user_flag_load: mov (%rcx), %rax\n"
".Luser_sgdt: movabs $((K4_USER_STACK_PFN << 12) + 128), %rdi\n"
"k4_user_sgdt: sgdt (%rdi)\n"            /* #GP with CR4.UMIP; the destination is mapped writable */
"    jmp .Luser_leave\n"
".size k4_user_start, .-k4_user_start\n"
".popsection\n"

/* A step of the supervisor (kvm_guest_run.aln), given guest RAM as a slice from physical address 0. */
".macro k4_step entry\n"
"    xor %edi, %edi\n"
"    mov $K4_RAM, %esi\n"
"    call \\entry\n"
".endm\n"

/* Performs the action in RAX that a step returned (a domain root to enter, or a number of frames to scrub), then takes
 * the next step. k4_boot takes the first one. */
".pushsection .text\n"
".p2align 6\n"
".type k4_run,@function\n"
"k4_run:\n"
"    cmp $K4_DOMAIN_PAGES, %rax\n    jbe .Lscrub\n"
"    mov %rax, %rdi\n"
"    movabs $(K4_USER_BASE_PFN << 12), %rsi\n"
"    movabs $((K4_USER_STACK_PFN << 12) + K4_PAGE - 8), %rdx\n"
"    call k4_enter_user\n"
"    mov %rdx, %rcx\n"                   /* user RIP of the trap, and its vector (0x80 for SYSCALL) */
"    mov %rax, %rdx\n"
"    k4_step k4_resume\n    jmp k4_run\n"
".Lscrub:\n"
"    mov %eax, %edx\n"
"    test %edx, %edx\n    jz k4_unexpected_trap\n"
"    lea k4_scrub(%rip), %rsi\n"
"    xor %eax, %eax\n"
"    cld\n"
"1:  mov (%rsi), %rdi\n"
"    mov $(K4_PAGE / 8), %ecx\n"
"    rep stosq\n"
"    add $8, %rsi\n"
"    dec %edx\n    jnz 1b\n"
"    mov $0x100, %edx\n"
"    xor %ecx, %ecx\n"
"    k4_step k4_resume\n    jmp k4_run\n"
".size k4_run, .-k4_run\n"
".popsection\n"
".pushsection .k4_trap,\"ax\",@progbits\n"
".global k4_boot, k4_die\n"
"k4_boot: k4_step k4_main\n    jmp k4_run\n"
"k4_die: mov $0xff, %edx\n"              /* k4_fatal(RAM, error 0xff, detail 0) */
"    xor %ecx, %ecx\n"
"    k4_step k4_fatal\n    ud2\n"
".popsection\n"

/* K4Link (kvm_guest_abi.aln) at the fixed address K4_LINK: what the supervisor must know about the image. User
 * addresses are RIPs in the alias at K4_USER_BASE. The table of exception stubs in kvm_guest.S follows. */
".pushsection .k4_link,\"a\",@progbits\n"
".global k4_link\n"
"k4_link:\n"
"    .quad k4_bss_start, k4_bss_end, k4_user_page, k4_user_syscall, k4_unexpected_trap, k4_exception_vectors\n"
"    .quad k4_idt, k4_tss, k4_trap_saved_rflags\n"
"    .irp rip, after_syscall, after_flag_syscall, ud2, df_ud2, load, flag_load, sgdt\n"
"    .quad (K4_USER_BASE_PFN << 12) + k4_user_\\rip - k4_user_start\n"
"    .endr\n"
".popsection\n");

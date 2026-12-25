/* Process boundary of the K4 density VMM on Linux/x86-64; all logic is Typed Alien-S (kvm_host_main.aln).
 * Only what Typed Alien-S cannot express is here: main and its argv strings, buffers whose address the kernel needs,
 * and the function addresses for sigaction and pthread_create. */
#include <errno.h>
#include <pthread.h>
#include <signal.h>
#include <string.h>

#include "kvm_abi.h"
#include "kvm_host.h"

#define BUF(x) x, (int64_t)sizeof(x)
#define ADDR(x) (int64_t)(uintptr_t)(x)

extern const uint8_t k4_guest_elf_start[], k4_guest_elf_end[], k4_guest_layout[], k4_guest_layout_end[];

/* Host state, guest RAM, kvm_run and the --kernel file. Guest RAM and kvm_run are mapped over their buffers. */
static _Alignas(K4_PAGE) uint8_t io[49 * K4_PAGE], ram[K4_RAM], run[16 * K4_PAGE], elf[K4_RAM + 0x100000];

/* SIGUSR1 only interrupts KVM_RUN. */
static void on_kick(int sig) { (void)sig; }

static void *watchdog(void *arg) {
    (void)arg;
    (void)k4h_watchdog(BUF(io), BUF(run));
    return NULL;
}

int main(int argc, char **argv) {
    const struct sigaction kick = {.sa_handler = on_kick};
    pthread_t thread;
    k4h_init(BUF(io), ADDR(io), ADDR(ram), ADDR(run), ADDR(elf));
    for (int i = 0; i < argc; ++i)
        k4h_arg(BUF(io), i, (const uint8_t *)argv[i], (int64_t)strlen(argv[i]), ADDR(argv[i]));
    const int64_t timeout = k4h_args_end(BUF(io));
    k4h_signals(BUF(io), sigaction(SIGUSR1, &kick, NULL) == 0 ? 0 : errno);
    const int failed = timeout > 0 ? pthread_create(&thread, NULL, watchdog, NULL) : 0;
    return (int)k4h_main(BUF(io), BUF(ram), BUF(run), BUF(elf),
                         k4_guest_elf_start, ADDR(k4_guest_elf_end) - ADDR(k4_guest_elf_start),
                         k4_guest_layout, ADDR(k4_guest_layout_end) - ADDR(k4_guest_layout), failed);
}

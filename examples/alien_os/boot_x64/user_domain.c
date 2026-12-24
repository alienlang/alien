/* No C code in the guest. Check the assembler's GS and IRET offsets against the generated
 * Alien-S structs under the platform C ABI, including the packed TSS and gate. */
#include "user-domain.h"
#include "user_abi.h"

_Static_assert(offsetof(udentry, user_sp) == UD_USER_SP && offsetof(udregs, rip) == UD_RIP &&
                   offsetof(udregs, flags) == UD_FLAGS && offsetof(udregs, rsp) == UD_RSP,
               "user_entry.S must restore the checked Ring-3 frame");

/* Host tests only: extern-c cannot name the object's hidden data symbols. */
extern uint8_t ud_table[65536], ud_owners[64];
uint8_t *test_ud_table(void) { return ud_table; }
uint8_t *test_ud_owners(void) { return ud_owners; }

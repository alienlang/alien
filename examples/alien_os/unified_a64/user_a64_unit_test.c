/* examples/alien_os/unified_a64/user_a64_unit_test.c -- Live EM_AARCH64 qemu-aarch64 unit harness
 * exercising the pure policy, admission, path, and AOSN1-A64 UDP framing logic of all 4 EL0 services
 * (user_a64_init.c, user_a64_blk.c, user_a64_files.c, user_a64_nic.c), linked by a64_elf_linker.aln. */
#define A64_USER_UNIT_TEST 1
#include "user_a64_rt.h"

/* Satisfy A64_USER_UNIT_TEST syscall hook (unused by pure helper tests). */
int64_t a64_unit_svc_hook(uint64_t nr, uint64_t a0, uint64_t a1, uint64_t a2,
                          uint64_t a3, uint64_t a4, uint64_t a5, uint64_t *out_x1) {
  (void)nr; (void)a0; (void)a1; (void)a2; (void)a3; (void)a4; (void)a5;
  if (out_x1 != NULL) {
    *out_x1 = 0ULL;
  }
  return 0LL;
}

extern uint32_t a64_init_fault_policy(uint32_t fault_dom, uint32_t nic_respawns, uint32_t max_respawns);
extern uint32_t a64_blk_admit_request(uint32_t src_dom, uint16_t op, uint32_t lba);
extern int      a64_files_path_valid(const uint8_t *path, uint32_t len);
extern uint32_t a64_files_space_op_admit(uint32_t src_dom, uint32_t space_id, uint16_t op);
extern uint32_t a64_files_udp_export_admit(uint32_t src_dom, uint32_t dst_ipv4_be,
                                           uint16_t dst_port, uint32_t payload_len);
extern uint32_t a64_nic_admit_ipc(uint32_t src_dom, uint16_t op);
extern uint16_t a64_nic_ipv4_checksum(const uint8_t *hdr, uint32_t len);
extern uint32_t a64_nic_build_udp_frame(uint8_t *out, uint32_t out_cap,
                                        uint32_t src_ip_be, uint32_t dst_ip_be,
                                        uint16_t src_port, uint16_t dst_port,
                                        const uint8_t *payload, uint32_t payload_len);

static void linux_write(const char *s, uint64_t len) {
  register uint64_t x0 __asm__("x0") = 1ULL;
  register uint64_t x1 __asm__("x1") = (uint64_t)(uintptr_t)s;
  register uint64_t x2 __asm__("x2") = len;
  register uint64_t x8 __asm__("x8") = 64ULL; /* __NR_write */
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x8) : "memory");
}

static void linux_exit(uint64_t code) {
  register uint64_t x0 __asm__("x0") = code;
  register uint64_t x8 __asm__("x8") = 94ULL; /* __NR_exit_group */
  __asm__ volatile("svc #0" : : "r"(x0), "r"(x8) : "memory");
  for (;;) {}
}

static uint32_t g_checks = 0U;
static uint8_t  g_frame[256];

#define CHK(cond, code) do { \
  g_checks++; \
  if (!(cond)) { linux_exit((uint64_t)(code)); } \
} while (0)

int run_all_user_unit_checks(void) {
  /* 1. user_a64_init: fault supervision policy */
  CHK(a64_init_fault_policy(A64_DOM_BLK, 0U, 4U) == 2U, 10);
  CHK(a64_init_fault_policy(A64_DOM_FILES, 0U, 4U) == 2U, 11);
  CHK(a64_init_fault_policy(A64_DOM_NIC, 0U, 4U) == 1U, 12);
  CHK(a64_init_fault_policy(A64_DOM_NIC, 3U, 4U) == 1U, 13);
  CHK(a64_init_fault_policy(A64_DOM_NIC, 4U, 4U) == 2U, 14);
  CHK(a64_init_fault_policy(99U, 0U, 4U) == 0U, 15);

  /* 2. user_a64_blk: caller & Region-3 LBA bounds admission */
  CHK(a64_blk_admit_request(A64_DOM_FILES, OP_BLK_PING, 1U) == CAP_ERR_OK, 20);
  CHK(a64_blk_admit_request(A64_DOM_INIT, OP_BLK_PING, 1U) == CAP_ERR_OK, 21);
  CHK(a64_blk_admit_request(A64_DOM_NIC, OP_BLK_PING, 1U) == CAP_ERR_PERM, 22);
  CHK(a64_blk_admit_request(A64_DOM_FILES, OP_BLK_READ_4K, 1026U) == CAP_ERR_OK, 23);
  CHK(a64_blk_admit_request(A64_DOM_FILES, OP_BLK_WRITE_4K, 2047U) == CAP_ERR_OK, 24);
  CHK(a64_blk_admit_request(A64_DOM_FILES, OP_BLK_WRITE_4K, 0U) == CAP_ERR_RO, 25);
  CHK(a64_blk_admit_request(A64_DOM_FILES, OP_BLK_READ_4K, 1025U) == CAP_ERR_RO, 26);
  CHK(a64_blk_admit_request(A64_DOM_FILES, OP_BLK_WRITE_4K, 2048U) == CAP_ERR_RO, 27);
  CHK(a64_blk_admit_request(A64_DOM_INIT, OP_BLK_WRITE_4K, 1026U) == CAP_ERR_PERM, 28);
  CHK(a64_blk_admit_request(A64_DOM_FILES, OP_BLK_FLUSH, 0U) == CAP_ERR_OK, 29);
  CHK(a64_blk_admit_request(A64_DOM_INIT, OP_BLK_FLUSH, 0U) == CAP_ERR_PERM, 30);
  CHK(a64_blk_admit_request(A64_DOM_FILES, 0x9999U, 1026U) == CAP_ERR_NOSYS, 31);

  /* 3. user_a64_files: path, AOSP1 space grants, and AOSN1-A64 UDP export policy */
  static const uint8_t p_ok1[] = "etc/os-release";
  static const uint8_t p_ok2[] = "photos/2026/img_01.png";
  static const uint8_t p_bad1[] = "/etc/os-release";
  static const uint8_t p_bad2[] = "etc/../shadow";
  static const uint8_t p_bad3[] = "a//b";
  static const uint8_t p_bad4[] = "a/./b";
  static const uint8_t p_bad5[] = "dir/";
  CHK(a64_files_path_valid(p_ok1, 14U) == 1, 40);
  CHK(a64_files_path_valid(p_ok2, 22U) == 1, 41);
  CHK(a64_files_path_valid(p_ok1, 0U) == 0, 42);
  CHK(a64_files_path_valid(p_bad1, 15U) == 0, 43);
  CHK(a64_files_path_valid(p_bad2, 13U) == 0, 44);
  CHK(a64_files_path_valid(p_bad3, 4U) == 0, 45);
  CHK(a64_files_path_valid(p_bad4, 5U) == 0, 46);
  CHK(a64_files_path_valid(p_bad5, 4U) == 0, 47);

  CHK(a64_files_space_op_admit(A64_DOM_FILES, 1U, OP_FS_READ) == CAP_ERR_OK, 50);
  CHK(a64_files_space_op_admit(A64_DOM_FILES, 1U, OP_FS_WRITE) == CAP_ERR_RO, 51);
  CHK(a64_files_space_op_admit(A64_DOM_FILES, 2U, OP_FS_CREATE) == CAP_ERR_OK, 52);
  CHK(a64_files_space_op_admit(A64_DOM_INIT, 3U, OP_FS_WRITE) == CAP_ERR_OK, 53);
  CHK(a64_files_space_op_admit(A64_DOM_INIT, 2U, OP_FS_READ) == CAP_ERR_PERM, 54);
  CHK(a64_files_space_op_admit(A64_DOM_BLK, 3U, OP_FS_READ) == CAP_ERR_PERM, 55);
  CHK(a64_files_space_op_admit(A64_DOM_NIC, 3U, OP_FS_STAT) == CAP_ERR_PERM, 56);

  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0x0a000202U, 4433U, 128U) == CAP_ERR_OK, 60);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0x0a000202U, 5514U, 1400U) == CAP_ERR_OK, 61);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0x0a000202U, 80U, 64U) == CAP_ERR_PERM, 62);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0x7f000001U, 4433U, 64U) == CAP_ERR_PERM, 63);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0xa9fe0101U, 4433U, 64U) == CAP_ERR_PERM, 64);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0xe0000001U, 4433U, 64U) == CAP_ERR_PERM, 65);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0x0a000202U, 4433U, 0U) == CAP_ERR_SIZE, 66);
  CHK(a64_files_udp_export_admit(A64_DOM_FILES, 0x0a000202U, 4433U, 1401U) == CAP_ERR_SIZE, 67);
  CHK(a64_files_udp_export_admit(A64_DOM_NIC, 0x0a000202U, 4433U, 64U) == CAP_ERR_PERM, 68);

  /* 4. user_a64_nic: IPC admission & AOSN1-A64 Ethernet/IPv4/UDP frame encoder + RFC 791 checksum */
  CHK(a64_nic_admit_ipc(A64_DOM_KERNEL, OP_NIC_TX_RX_CTRL) == CAP_ERR_OK, 70);
  CHK(a64_nic_admit_ipc(A64_DOM_FILES, OP_NIC_TX_RX_CTRL) == CAP_ERR_PERM, 71);
  CHK(a64_nic_admit_ipc(A64_DOM_FILES, OP_NET_UDP_DIAL_SEND) == CAP_ERR_OK, 72);
  CHK(a64_nic_admit_ipc(A64_DOM_INIT, OP_NET_UDP_DIAL_SEND) == CAP_ERR_PERM, 73);
  CHK(a64_nic_admit_ipc(A64_DOM_BLK, OP_NET_RECV) == CAP_ERR_PERM, 74);

  static const uint8_t payload[] = "CAPSTONE-A64";
  uint32_t flen = a64_nic_build_udp_frame(g_frame, (uint32_t)sizeof(g_frame),
                                          0x0a00020fU, 0x0a000202U, 49152U, 4433U, payload, 12U);
  CHK(flen == 54U, 80);
  CHK(g_frame[12] == 0x08U && g_frame[13] == 0x00U, 81);
  CHK(g_frame[14] == 0x45U && g_frame[23] == 17U, 82);
  /* RFC 791 checksum verification over the 20-byte IPv4 header including checksum field must yield 0. */
  CHK(a64_nic_ipv4_checksum(g_frame + 14U, 20U) == 0U, 83);
  CHK(u_memeq(g_frame + 42U, payload, 12U) == 1, 84);
  /* Negative framing rejections */
  CHK(a64_nic_build_udp_frame(g_frame, 32U, 0x0a00020fU, 0x0a000202U, 49152U, 4433U, payload, 12U) == 0U, 85);
  CHK(a64_nic_build_udp_frame(g_frame, 256U, 0x0a00020fU, 0x7f000001U, 49152U, 4433U, payload, 12U) == 0U, 86);
  CHK(a64_nic_build_udp_frame(g_frame, 256U, 0x0a00020fU, 0x0a000202U, 49152U, 0U, payload, 12U) == 0U, 87);
  CHK(a64_nic_build_udp_frame(g_frame, 256U, 0x0a00020fU, 0x0a000202U, 49152U, 4433U, payload, 1401U) == 0U, 88);

  return (g_checks == 56U) ? 0 : 99;
}

__attribute__((section(".text.start")))
void _start(void) {
  int rc = run_all_user_unit_checks();
  if (rc == 0) {
    static const char ok_msg[] = "PASS qemu-aarch64 EL0 services unit checks (56/56 checks: init+blk+files+nic)\n";
    linux_write(ok_msg, sizeof(ok_msg) - 1U);
  }
  linux_exit((uint64_t)rc);
}

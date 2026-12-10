/*
 * tests/os_bpk_tpm_sim.c -- Rootless TCG TPM 2.0 reference simulator bridge (libtpms v0.9+)
 *
 * Wraps the real libtpms TPM 2.0 reference engine behind a minimal localhost TCP framed RPC
 * on an OS-assigned ephemeral port (127.0.0.1:0, zero port collisions) so AlienOS Stage 1
 * (lib/os_keystore_tpm_s1.aln) and runtime (lib/os_keystore_tpm.aln) test suites can certify
 * every TPM 2.0 command, policy digest, HMAC, creation evidence, disorderly reset, TPM Restart,
 * and hostile-transport attack (Section 12 item 5) against an independent TCG TPM 2.0 engine.
 *
 * Framed TCP request protocol (big-endian lengths):
 *   0x01 <u32 len> <cmd[len]> : execute raw TPM 2.0 command via TPMLIB_Process -> <u32 rlen> <rsp[rlen]>
 *   0x02                      : clean power cycle (Shutdown CLEAR + save PERMANENT + Startup CLEAR) -> <u32 0>
 *   0x03                      : disorderly reset (save PERMANENT without Shutdown + Startup CLEAR) -> <u32 0>
 *   0x04                      : TPM Restart / S3 resume (Shutdown STATE + save PERM+VOL + Startup STATE) -> <u32 0>
 *   0x06                      : clean terminate & exit 0 -> <u32 0>
 *
 * Build: gcc -O2 -std=c11 -Wall -Wextra -Werror -I$HOME/.local/include tests/os_bpk_tpm_sim.c \
 *            $HOME/.local/lib/libtpms.a -lcrypto -o $HOME/.local/bin/alien-libtpms-sim
 */

#define _POSIX_C_SOURCE 200809L

#include <arpa/inet.h>
#include <errno.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>

#include <libtpms/tpm_error.h>
#include <libtpms/tpm_library.h>
#include <libtpms/tpm_memory.h>

static int read_exact(int fd, uint8_t *buf, size_t n) {
    size_t got = 0;
    while (got < n) {
        ssize_t r = read(fd, buf + got, n - got);
        if (r < 0 && errno == EINTR) continue;
        if (r <= 0) return -1;
        got += (size_t)r;
    }
    return 0;
}

static int write_exact(int fd, const uint8_t *buf, size_t n) {
    size_t sent = 0;
    while (sent < n) {
        ssize_t w = write(fd, buf + sent, n - sent);
        if (w < 0 && errno == EINTR) continue;
        if (w <= 0) return -1;
        sent += (size_t)w;
    }
    return 0;
}

static uint32_t rd_be32(const uint8_t b[4]) {
    return ((uint32_t)b[0] << 24) | ((uint32_t)b[1] << 16) | ((uint32_t)b[2] << 8) | (uint32_t)b[3];
}

static void wr_be32(uint8_t b[4], uint32_t v) {
    b[0] = (uint8_t)(v >> 24);
    b[1] = (uint8_t)(v >> 16);
    b[2] = (uint8_t)(v >> 8);
    b[3] = (uint8_t)v;
}

static int tpm_run_internal(const uint8_t *cmd, uint32_t clen) {
    uint8_t *rsp = NULL;
    uint32_t rlen = 0, rbuf = 0;
    TPM_RESULT rc = TPMLIB_Process(&rsp, &rlen, &rbuf, (unsigned char *)cmd, clen);
    int ok = (rc == TPM_SUCCESS && rlen >= 10 && rd_be32(rsp + 6) == 0);
    TPM_Free(rsp);
    return ok ? 0 : -1;
}

static int tpm_startup(uint16_t su_type) {
    uint8_t cmd[12] = {0x80, 0x01, 0, 0, 0, 12, 0, 0, 0x01, 0x44, (uint8_t)(su_type >> 8), (uint8_t)su_type};
    return tpm_run_internal(cmd, 12);
}

static int tpm_shutdown(uint16_t su_type) {
    uint8_t cmd[12] = {0x80, 0x01, 0, 0, 0, 12, 0, 0, 0x01, 0x45, (uint8_t)(su_type >> 8), (uint8_t)su_type};
    return tpm_run_internal(cmd, 12);
}

static int tpm_reset_cycle(int mode) {
    /* mode: 2 = clean CLEAR, 3 = disorderly CLEAR, 4 = S3 TPM Restart (Shutdown STATE + SAVESTATE + Startup STATE) */
    unsigned char *perm = NULL, *save = NULL;
    uint32_t perm_len = 0, save_len = 0;
    if (mode == 2 && tpm_shutdown(0x0000) != 0) return -1;
    if (mode == 4) {
        if (tpm_shutdown(0x0001) != 0) return -1;
        if (TPMLIB_GetState(TPMLIB_STATE_SAVE_STATE, &save, &save_len) != TPM_SUCCESS) return -1;
    }
    if (TPMLIB_GetState(TPMLIB_STATE_PERMANENT, &perm, &perm_len) != TPM_SUCCESS) {
        free(save);
        return -1;
    }
    TPMLIB_Terminate();
    if (TPMLIB_ChooseTPMVersion(TPMLIB_TPM_VERSION_2) != TPM_SUCCESS) {
        free(perm); free(save);
        return -1;
    }
    if (TPMLIB_SetState(TPMLIB_STATE_PERMANENT, perm, perm_len) != TPM_SUCCESS) {
        free(perm); free(save);
        return -1;
    }
    if (mode == 4 && TPMLIB_SetState(TPMLIB_STATE_SAVE_STATE, save, save_len) != TPM_SUCCESS) {
        free(perm); free(save);
        return -1;
    }
    free(perm);
    free(save);
    if (TPMLIB_MainInit() != TPM_SUCCESS) return -1;
    return tpm_startup(mode == 4 ? 0x0001 : 0x0000);
}

static int handle_client(int cfd) {
    for (;;) {
        uint8_t op = 0;
        if (read_exact(cfd, &op, 1) != 0) return 0; /* client closed */
        if (op == 0x01) {
            uint8_t lb[4];
            if (read_exact(cfd, lb, 4) != 0) return 0;
            uint32_t clen = rd_be32(lb);
            if (clen == 0 || clen > 8192) return -1;
            uint8_t cmd[8192];
            if (read_exact(cfd, cmd, clen) != 0) return 0;
            uint8_t *rsp = NULL;
            uint32_t rlen = 0, rbuf = 0;
            TPM_RESULT rc = TPMLIB_Process(&rsp, &rlen, &rbuf, cmd, clen);
            if (rc != TPM_SUCCESS || !rsp) {
                TPM_Free(rsp);
                uint8_t z[4] = {0, 0, 0, 0};
                (void)write_exact(cfd, z, 4);
                return -1;
            }
            uint8_t rlb[4];
            wr_be32(rlb, rlen);
            int werr = write_exact(cfd, rlb, 4) || write_exact(cfd, rsp, rlen);
            TPM_Free(rsp);
            if (werr) return 0;
        } else if (op == 0x02 || op == 0x03 || op == 0x04) {
            int r = tpm_reset_cycle((int)op);
            uint8_t rb[4];
            wr_be32(rb, r == 0 ? 0u : 1u);
            (void)write_exact(cfd, rb, 4);
            if (r != 0) return -1; /* terminate session immediately if libtpms engine failed to re-init */
        } else if (op == 0x06) {
            uint8_t z[4] = {0, 0, 0, 0};
            (void)write_exact(cfd, z, 4);
            return 1; /* clean exit requested */
        } else {
            return -1;
        }
    }
}

int main(int argc, char **argv) {
    const char *port_file = NULL;
    const char *state_dir = NULL;
    int timeout_sec = 120;
    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--port-file") == 0 && i + 1 < argc) port_file = argv[++i];
        else if (strcmp(argv[i], "--state-dir") == 0 && i + 1 < argc) state_dir = argv[++i];
        else if (strcmp(argv[i], "--timeout-sec") == 0 && i + 1 < argc) timeout_sec = atoi(argv[++i]);
        else { fprintf(stderr, "usage: %s --port-file <path> [--state-dir <dir>] [--timeout-sec N]\n", argv[0]); return 2; }
    }
    if (!port_file || port_file[0] == '\0') { fprintf(stderr, "missing --port-file\n"); return 2; }
    if (timeout_sec < 1) timeout_sec = 1;
    if (timeout_sec > 3600) timeout_sec = 3600;

    /* Resolve port_file path BEFORE chdir(state_dir) so relative --port-file works cleanly */
    char abs_pf[1024];
    if (port_file[0] == '/') {
        int n = snprintf(abs_pf, sizeof(abs_pf), "%s", port_file);
        if (n <= 0 || (size_t)n >= sizeof(abs_pf)) { fprintf(stderr, "port-file path too long\n"); return 2; }
    } else {
        char cwd[768];
        if (!getcwd(cwd, sizeof(cwd))) { perror("getcwd"); return 1; }
        int n = snprintf(abs_pf, sizeof(abs_pf), "%s/%s", cwd, port_file);
        if (n <= 0 || (size_t)n >= sizeof(abs_pf)) { fprintf(stderr, "port-file path too long\n"); return 2; }
    }
    char tmp_path[1024];
    int tn = snprintf(tmp_path, sizeof(tmp_path), "%s.tmp", abs_pf);
    if (tn <= 0 || (size_t)tn >= sizeof(tmp_path)) { fprintf(stderr, "tmp port-file path too long\n"); return 2; }

    if (state_dir && chdir(state_dir) != 0) { perror("chdir"); return 1; }
    signal(SIGPIPE, SIG_IGN);

    if (TPMLIB_ChooseTPMVersion(TPMLIB_TPM_VERSION_2) != TPM_SUCCESS ||
        TPMLIB_MainInit() != TPM_SUCCESS || tpm_startup(0x0000) != 0) {
        fprintf(stderr, "libtpms TPM 2.0 init failed\n");
        return 1;
    }

    int lfd = socket(AF_INET, SOCK_STREAM, 0);
    if (lfd < 0) { perror("socket"); TPMLIB_Terminate(); return 1; }
    int one = 1;
    setsockopt(lfd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof(one));
    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    addr.sin_port = 0;
    if (bind(lfd, (struct sockaddr *)&addr, sizeof(addr)) != 0 || listen(lfd, 8) != 0) {
        perror("bind/listen");
        close(lfd);
        TPMLIB_Terminate();
        return 1;
    }
    socklen_t alen = sizeof(addr);
    if (getsockname(lfd, (struct sockaddr *)&addr, &alen) != 0) {
        perror("getsockname");
        close(lfd);
        TPMLIB_Terminate();
        return 1;
    }
    uint16_t port = ntohs(addr.sin_port);
    FILE *pf = fopen(tmp_path, "w");
    if (!pf) { perror("fopen port-file"); close(lfd); TPMLIB_Terminate(); return 1; }
    int wr_ok = (fprintf(pf, "%u\n", (unsigned)port) > 0);
    if (fclose(pf) != 0 || !wr_ok) {
        perror("write/close port-file");
        (void)unlink(tmp_path);
        close(lfd);
        TPMLIB_Terminate();
        return 1;
    }
    if (rename(tmp_path, abs_pf) != 0) {
        perror("rename port-file");
        (void)unlink(tmp_path);
        close(lfd);
        TPMLIB_Terminate();
        return 1;
    }

    struct timeval tv;
    tv.tv_sec = timeout_sec;
    tv.tv_usec = 0;
    for (;;) {
        struct pollfd pfd;
        pfd.fd = lfd;
        pfd.events = POLLIN;
        int pr = poll(&pfd, 1, timeout_sec * 1000);
        if (pr < 0) {
            if (errno == EINTR) continue;
            break;
        }
        if (pr == 0) break; /* idle timeout */
        int cfd = accept(lfd, NULL, NULL);
        if (cfd < 0) continue;
        setsockopt(cfd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof(one));
        setsockopt(cfd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
        setsockopt(cfd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
        int done = handle_client(cfd);
        close(cfd);
        if (done != 0) break; /* clean exit (1) or fatal engine error (-1) */
    }

    close(lfd);
    TPMLIB_Terminate();
    return 0;
}

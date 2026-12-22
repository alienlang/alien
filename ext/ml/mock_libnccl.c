/* Thin C-ABI / POSIX logging shim for mock_libnccl.so; all pure mock NCCL validation,
 * FP16/BF16/F32 collective math, and buffer transfers live in zero-UND mock_libnccl_fs.aln. */
#define _GNU_SOURCE
#include <fcntl.h>
#include <stdarg.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include "rt_device_abi.h"

typedef CUstream cudaStream_t;
typedef struct ncclComm { int32_t nranks; int32_t rank; } MockComm;
_Static_assert(sizeof(MockComm) == 8 && offsetof(MockComm, nranks) == 0 && offsetof(MockComm, rank) == 4,
               "MockComm layout must match mock_libnccl_fs.aln");

extern int32_t mock_nccl_fs_env_is_one(const char *p);
extern int32_t mock_nccl_fs_get_unique_id(void *uid);
extern int32_t mock_nccl_fs_init_comm(void *mc, int32_t nranks, int32_t rank);
extern int32_t mock_nccl_fs_allreduce(const void *sb, void *rb, uint64_t cnt, int32_t dt, int32_t op, void *comm, const char *sum_env);
extern int32_t mock_nccl_fs_allgather(const void *sb, void *rb, uint64_t scnt, int32_t dt, void *comm);
extern int32_t mock_nccl_fs_reduce_scatter(const void *sb, void *rb, uint64_t rcnt, int32_t dt, int32_t op, void *comm);
extern int32_t mock_nccl_fs_broadcast(const void *sb, void *rb, uint64_t cnt, int32_t dt);
extern int32_t mock_nccl_fs_send(const void *sb, uint64_t cnt, int32_t dt, int32_t peer, void *comm, int32_t *out_first);
extern int32_t mock_nccl_fs_recv(void *rb, uint64_t cnt, int32_t dt, int32_t peer, void *comm);

static ncclResult_t mock_done(int32_t rc, const char *fmt, ...) {
    if (rc != ncclSuccess) return rc;
    const char *path = getenv("ALIEN_ML_MOCK_NCCL_LOG");
    if (!path || !path[0]) return ncclSuccess;
    int fd = open(path, O_WRONLY | O_CREAT | O_APPEND | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return ncclSuccess;
    char buf[160];
    va_list ap;
    va_start(ap, fmt);
    int n = vsnprintf(buf, sizeof(buf) - 1, fmt, ap);
    va_end(ap);
    if (n > 0) {
        size_t len = (size_t)n < sizeof(buf) - 1 ? (size_t)n : sizeof(buf) - 2;
        buf[len++] = '\n';
        ssize_t r = write(fd, buf, len);
        (void)r;
    }
    close(fd);
    return ncclSuccess;
}

ncclResult_t ncclGetUniqueId(ncclUniqueId *uniqueId) {
    return mock_done(mock_nccl_fs_get_unique_id(uniqueId), "ncclGetUniqueId");
}

ncclResult_t ncclCommInitRank(ncclComm_t *comm, int nranks, ncclUniqueId commId, int rank) {
    (void)commId;
    if (nranks <= 0 || rank < 0 || rank >= nranks) return 4;
    MockComm *mc = (MockComm *)calloc(1, sizeof(MockComm));
    int32_t rc = mock_nccl_fs_init_comm(mc, nranks, rank);
    if (rc != ncclSuccess) { free(mc); return rc; }
    if (comm) *comm = (ncclComm_t)mc;
    return mock_done(ncclSuccess, "ncclCommInitRank nranks=%d rank=%d", nranks, rank);
}

ncclResult_t ncclAllReduce(const void *sb, void *rb, size_t cnt, ncclDataType_t dt, ncclRedOp_t op, ncclComm_t comm, cudaStream_t s) {
    (void)s;
    int32_t rc = mock_nccl_fs_allreduce(sb, rb, (uint64_t)cnt, (int32_t)dt, (int32_t)op, comm, getenv("ALIEN_ML_MOCK_NCCL_SUM_F32"));
    if (mock_nccl_fs_env_is_one(getenv("ALIEN_ML_MOCK_NCCL_LOG_PTRS")))
        return mock_done(rc, "ncclAllReduce count=%zu datatype=%d op=%d send=0x%llx recv=0x%llx",
                         cnt, dt, op, (unsigned long long)(uintptr_t)sb, (unsigned long long)(uintptr_t)rb);
    return mock_done(rc, "ncclAllReduce count=%zu datatype=%d op=%d", cnt, dt, op);
}

ncclResult_t ncclAllGather(const void *sb, void *rb, size_t scnt, ncclDataType_t dt, ncclComm_t comm, cudaStream_t s) {
    (void)s;
    return mock_done(mock_nccl_fs_allgather(sb, rb, (uint64_t)scnt, (int32_t)dt, comm),
                     "ncclAllGather sendcount=%zu datatype=%d", scnt, dt);
}

ncclResult_t ncclReduceScatter(const void *sb, void *rb, size_t rcnt, ncclDataType_t dt, ncclRedOp_t op, ncclComm_t comm, cudaStream_t s) {
    (void)s;
    return mock_done(mock_nccl_fs_reduce_scatter(sb, rb, (uint64_t)rcnt, (int32_t)dt, (int32_t)op, comm),
                     "ncclReduceScatter recvcount=%zu datatype=%d op=%d", rcnt, dt, op);
}

ncclResult_t ncclBroadcast(const void *sb, void *rb, size_t cnt, ncclDataType_t dt, int root, ncclComm_t comm, cudaStream_t s) {
    (void)comm; (void)s;
    return mock_done(mock_nccl_fs_broadcast(sb, rb, (uint64_t)cnt, (int32_t)dt),
                     "ncclBroadcast count=%zu datatype=%d root=%d", cnt, dt, root);
}

ncclResult_t ncclGroupStart(void) { return mock_done(ncclSuccess, "ncclGroupStart"); }
ncclResult_t ncclGroupEnd(void)   { return mock_done(ncclSuccess, "ncclGroupEnd"); }

ncclResult_t ncclSend(const void *sb, size_t cnt, ncclDataType_t dt, int peer, ncclComm_t comm, cudaStream_t s) {
    (void)s;
    int32_t b0 = 0;
    int32_t rc = mock_nccl_fs_send(sb, (uint64_t)cnt, (int32_t)dt, peer, comm, &b0);
    return mock_done(rc, "ncclSend count=%zu datatype=%d peer=%d first=%02x", cnt, dt, peer, (unsigned)b0);
}

ncclResult_t ncclRecv(void *rb, size_t cnt, ncclDataType_t dt, int peer, ncclComm_t comm, cudaStream_t s) {
    (void)s;
    return mock_done(mock_nccl_fs_recv(rb, (uint64_t)cnt, (int32_t)dt, peer, comm),
                     "ncclRecv count=%zu datatype=%d peer=%d", cnt, dt, peer);
}

ncclResult_t ncclCommGetAsyncError(ncclComm_t comm, ncclResult_t *e) { (void)comm; if (e) *e = ncclSuccess; return ncclSuccess; }
ncclResult_t ncclCommAbort(ncclComm_t comm)   { free(comm); return mock_done(ncclSuccess, "ncclCommAbort"); }
ncclResult_t ncclCommDestroy(ncclComm_t comm) { free(comm); return mock_done(ncclSuccess, "ncclCommDestroy"); }

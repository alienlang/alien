#define _GNU_SOURCE
#include <fcntl.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef int ncclResult_t;
typedef void *ncclComm_t;
typedef struct { char internal[128]; } ncclUniqueId;
typedef int ncclDataType_t;
typedef int ncclRedOp_t;
typedef void *cudaStream_t;

#define ncclSuccess 0
#define ncclInvalidArgument 4

static size_t mock_dtype_size(ncclDataType_t dt) {
    switch (dt) {
        case 0: case 1: return 1; /* int8, uint8 */
        case 2: case 3: return 4; /* int32, uint32 */
        case 4: case 5: return 8; /* int64, uint64 */
        case 6: return 2;         /* float16 */
        case 7: return 4;         /* float32 */
        case 8: return 8;         /* float64 */
        case 9: return 2;         /* bfloat16 */
        default: return 0;
    }
}

static void mock_log(const char *msg) {
    const char *path = getenv("ALIEN_ML_MOCK_NCCL_LOG");
    if (!path || path[0] == '\0') return;
    int fd = open(path, O_WRONLY | O_CREAT | O_APPEND | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (fd < 0) return;
    size_t len = strlen(msg);
    if (len > 0) {
        ssize_t r1 = write(fd, msg, len);
        (void)r1;
    }
    ssize_t r2 = write(fd, "\n", 1);
    (void)r2;
    close(fd);
}

typedef struct {
    int nranks;
    int rank;
} MockComm;

ncclResult_t ncclGetUniqueId(ncclUniqueId *uniqueId) {
    if (uniqueId) {
        memset(uniqueId, 0, sizeof(*uniqueId));
        memcpy(uniqueId->internal, "MOCK_NCCL_UID", 13);
    }
    mock_log("ncclGetUniqueId");
    return ncclSuccess;
}

ncclResult_t ncclCommInitRank(ncclComm_t *comm, int nranks, ncclUniqueId commId, int rank) {
    (void)commId;
    if (nranks <= 0 || rank < 0 || rank >= nranks) return ncclInvalidArgument;
    MockComm *mc = (MockComm *)calloc(1, sizeof(MockComm));
    if (!mc) return 1;
    mc->nranks = nranks;
    mc->rank = rank;
    if (comm) *comm = (ncclComm_t)mc;
    char buf[128];
    snprintf(buf, sizeof(buf), "ncclCommInitRank nranks=%d rank=%d", nranks, rank);
    mock_log(buf);
    return ncclSuccess;
}

ncclResult_t ncclAllReduce(const void *sendbuff, void *recvbuff, size_t count,
                           ncclDataType_t datatype, ncclRedOp_t op, ncclComm_t comm, cudaStream_t stream) {
    (void)comm;
    (void)stream;
    size_t es = mock_dtype_size(datatype);
    size_t nbytes = 0;
    if (es == 0 || __builtin_mul_overflow(count, es, &nbytes)) return ncclInvalidArgument;
    if (sendbuff && recvbuff && sendbuff != recvbuff && nbytes > 0) {
        memmove(recvbuff, sendbuff, nbytes);
    }
    char buf[128];
    snprintf(buf, sizeof(buf), "ncclAllReduce count=%zu datatype=%d op=%d", count, datatype, op);
    mock_log(buf);
    return ncclSuccess;
}

ncclResult_t ncclAllGather(const void *sendbuff, void *recvbuff, size_t sendcount,
                           ncclDataType_t datatype, ncclComm_t comm, cudaStream_t stream) {
    (void)stream;
    MockComm *mc = (MockComm *)comm;
    int nranks = mc ? mc->nranks : 1;
    if (nranks <= 0) return ncclInvalidArgument;
    size_t es = mock_dtype_size(datatype);
    size_t chunk_bytes = 0, total_bytes = 0;
    if (es == 0 || __builtin_mul_overflow(sendcount, es, &chunk_bytes) ||
        __builtin_mul_overflow((size_t)nranks, chunk_bytes, &total_bytes)) {
        return ncclInvalidArgument;
    }
    if (sendbuff && recvbuff && chunk_bytes > 0) {
        for (int r = nranks - 1; r >= 0; --r) {
            memmove((uint8_t *)recvbuff + (size_t)r * chunk_bytes, sendbuff, chunk_bytes);
        }
    }
    char buf[128];
    snprintf(buf, sizeof(buf), "ncclAllGather sendcount=%zu datatype=%d", sendcount, datatype);
    mock_log(buf);
    return ncclSuccess;
}

ncclResult_t ncclReduceScatter(const void *sendbuff, void *recvbuff, size_t recvcount,
                               ncclDataType_t datatype, ncclRedOp_t op, ncclComm_t comm, cudaStream_t stream) {
    (void)comm;
    (void)stream;
    size_t es = mock_dtype_size(datatype);
    size_t nbytes = 0;
    if (es == 0 || __builtin_mul_overflow(recvcount, es, &nbytes)) return ncclInvalidArgument;
    if (sendbuff && recvbuff && sendbuff != recvbuff && nbytes > 0) {
        memmove(recvbuff, sendbuff, nbytes);
    }
    char buf[128];
    snprintf(buf, sizeof(buf), "ncclReduceScatter recvcount=%zu datatype=%d op=%d", recvcount, datatype, op);
    mock_log(buf);
    return ncclSuccess;
}

ncclResult_t ncclBroadcast(const void *sendbuff, void *recvbuff, size_t count,
                           ncclDataType_t datatype, int root, ncclComm_t comm, cudaStream_t stream) {
    (void)comm;
    (void)stream;
    size_t es = mock_dtype_size(datatype);
    size_t nbytes = 0;
    if (es == 0 || __builtin_mul_overflow(count, es, &nbytes)) return ncclInvalidArgument;
    if (sendbuff && recvbuff && sendbuff != recvbuff && nbytes > 0) {
        memmove(recvbuff, sendbuff, nbytes);
    }
    char buf[128];
    snprintf(buf, sizeof(buf), "ncclBroadcast count=%zu datatype=%d root=%d", count, datatype, root);
    mock_log(buf);
    return ncclSuccess;
}

ncclResult_t ncclCommDestroy(ncclComm_t comm) {
    mock_log("ncclCommDestroy");
    free(comm);
    return ncclSuccess;
}

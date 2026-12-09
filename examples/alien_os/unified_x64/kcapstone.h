/* AlienOS Capstone Wave-1 internal kernel declarations. */
#ifndef ALIENOS_KCAPSTONE_H
#define ALIENOS_KCAPSTONE_H

#include "kernel.h"
#include "capstone_ipc.h"

/* Frame owner tags inside G_POOL (distinct from domain slot_idx + 1 in 1..16 and PT_OWNER 0xfe). */
#define SNAP_OWNER 0xfa
#define KERNEL_NETBROKER 0xfb
#define KERNEL_RECLAIM 0xfc
#define KERNEL_TRANSIT 0xfd

/* Move slot states (per-domain 16-slot U_MOVE sidecar). */
#define MOVE_SLOT_FREE 0u
#define MOVE_SLOT_RESERVED 1u
#define MOVE_SLOT_PUBLISHED 2u
#define MOVE_SLOT_MAPPED 3u

/* Health state machine for FloorPort single-word CAS election. */
#define HEALTH_NOT_READY 0u
#define HEALTH_LIVE 1u
#define HEALTH_ADVANCING 2u
#define HEALTH_COMMITTED 3u
#define HEALTH_INVALIDATED 4u

/* ReplyTicket table constants. */
#define REPLY_TICKET_CAP 64u
#define REPLY_TICKET_SHARED 56u
#define REPLY_TICKET_QUOTA 8u
#define TICKET_FREE 0u
#define TICKET_LIVE 1u
#define TICKET_EXPIRED_PENDING 2u

/* Kernel ObjectTable IDs for Capstone objects (disjoint from 0..8 and OBJ_DOM(0..15) = 16..31). */
#define OBJ_CONSENT 9u
#define OBJ_GPU 10u
#define OBJ_INP 11u
#define OBJ_FLOOR 13u
#define OBJ_SVC_EP_BASE 32u /* 32..37 for service endpoints if needed */

#endif

#ifndef PONWRT_NPU_PROFILER_ABI_H
#define PONWRT_NPU_PROFILER_ABI_H

/* Candidate wire ABI only. No shared memory address is assigned.
 * All words little endian. Single writer per record.
 * Writer publishes odd sequence, writes fields, then even sequence,
 * with appropriate platform memory barriers. Reader retries unless
 * both sequence reads match and are even. Generation changes invalidate
 * deltas across reset. Producer and reader must negotiate version.
 */
#include <stdint.h>
#include <stddef.h>

#define NPU_PROFILER_MAGIC UINT32_C(0x4e505246)
#define NPU_PROFILER_VERSION 1u
#define NPU_PROFILER_RECORD_BYTES 96u

enum npu_profiler_phase {
    NPU_PROFILER_WORK,
    NPU_PROFILER_POLL,
    NPU_PROFILER_WAIT,
    NPU_PROFILER_OTHER,
    NPU_PROFILER_PHASE_COUNT
};

struct npu_profiler_u64 {
    uint32_t lo;
    uint32_t hi;
};

struct npu_profiler_record {
    uint32_t sequence;
    uint32_t magic;
    uint32_t version;
    uint32_t record_bytes;
    uint32_t hart;
    uint32_t generation;
    uint32_t flags;
    uint32_t reserved0;
    struct npu_profiler_u64 cycles[NPU_PROFILER_PHASE_COUNT];
    struct npu_profiler_u64 tasks_completed;
    struct npu_profiler_u64 queue_drops;
    uint32_t queue_high_water;
    uint32_t queue_capacity;
    uint32_t reserved[2];
};

_Static_assert(sizeof(struct npu_profiler_record) == NPU_PROFILER_RECORD_BYTES,
               "profiler record size");
_Static_assert(offsetof(struct npu_profiler_record, cycles) == 32,
               "profiler cycles offset");

/* Called with successive samples of the same running 32-bit counter.
 * Valid only when fewer than 2^32 cycles elapsed between samples.
 * Caller must rebase on reset and publish using the sequence protocol.
 */
static inline void npu_profiler_add_delta(struct npu_profiler_u64 *total,
                                          uint32_t previous, uint32_t now)
{
    uint32_t old = total->lo;
    total->lo += (uint32_t)(now - previous);
    total->hi += total->lo < old;
}

#endif

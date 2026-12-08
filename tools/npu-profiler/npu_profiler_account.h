#ifndef PONWRT_NPU_PROFILER_ACCOUNT_H
#define PONWRT_NPU_PROFILER_ACCOUNT_H
#include "npu_profiler_abi.h"

/* Private producer state; never directly mapped into shared memory. */
struct npu_profiler_account {
    struct npu_profiler_record record;
    uint64_t last_cycle;
    enum npu_profiler_phase phase;
};

static inline void npu_profiler_add64(struct npu_profiler_u64 *v, uint64_t delta)
{
    uint32_t old = v->lo;
    v->lo += (uint32_t)delta;
    v->hi += (uint32_t)(delta >> 32) + (v->lo < old);
}

static inline int npu_profiler_account_init(struct npu_profiler_account *a,
    uint32_t hart, uint32_t generation, uint64_t now, uint32_t capacity)
{
    if (hart < 4 || hart > 6) return -1;
    *a = (struct npu_profiler_account){0};
    a->record.magic = NPU_PROFILER_MAGIC;
    a->record.version = NPU_PROFILER_VERSION;
    a->record.record_bytes = NPU_PROFILER_RECORD_BYTES;
    a->record.hart = hart;
    a->record.generation = generation;
    a->record.queue_capacity = capacity;
    a->last_cycle = now;
    a->phase = NPU_PROFILER_OTHER;
    return 0;
}

/* Charge elapsed cycles to the previous phase, not the incoming phase.
 * A backwards clock requires a new generation; leave state unchanged.
 */
static inline int npu_profiler_transition(struct npu_profiler_account *a,
    enum npu_profiler_phase next, uint64_t now)
{
    if ((unsigned int)next >= NPU_PROFILER_PHASE_COUNT ||
        now < a->last_cycle) return -1;
    npu_profiler_add64(&a->record.cycles[a->phase], now - a->last_cycle);
    a->last_cycle = now;
    a->phase = next;
    return 0;
}

static inline int npu_profiler_queue(struct npu_profiler_account *a,
    uint32_t depth, uint64_t drops)
{
    if (depth > a->record.queue_capacity) return -1;
    if (depth > a->record.queue_high_water)
        a->record.queue_high_water = depth;
    npu_profiler_add64(&a->record.queue_drops, drops);
    return 0;
}

static inline void npu_profiler_complete(struct npu_profiler_account *a,
    uint64_t count)
{
    npu_profiler_add64(&a->record.tasks_completed, count);
}
#endif

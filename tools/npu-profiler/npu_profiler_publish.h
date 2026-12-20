#ifndef PONWRT_NPU_PROFILER_PUBLISH_H
#define PONWRT_NPU_PROFILER_PUBLISH_H
#include "npu_profiler_account.h"

/* Only RV32 machine-mode firmware with accessible cycle CSRs may call this.
 * A board must establish CSR availability before enabling the profiler.
 */
#if defined(__riscv) && __riscv_xlen == 32
static inline uint64_t npu_profiler_cycle64(void)
{
    uint32_t hi, lo, again;
    do {
        __asm__ volatile("csrr %0, mcycleh" : "=r"(hi));
        __asm__ volatile("csrr %0, mcycle" : "=r"(lo));
        __asm__ volatile("csrr %0, mcycleh" : "=r"(again));
    } while (hi != again);
    return ((uint64_t)hi << 32) | lo;
}
#endif

/* Transport owns endian conversion, access width, cache maintenance and
 * ordering. barrier must order accesses across the host/NPU boundary.
 * Neither a volatile pointer nor a compiler fence alone is sufficient.
 * One writer per slot; initialize sequence only while readers are excluded.
 */
struct npu_profiler_io {
    void *ctx;
    void (*write_word)(void *ctx, unsigned int word, uint32_t value);
    uint32_t (*read_word)(void *ctx, unsigned int word);
    void (*barrier)(void *ctx);
};

static inline int npu_profiler_publish(const struct npu_profiler_io *io,
    const struct npu_profiler_account *a)
{
    uint32_t words[NPU_PROFILER_RECORD_BYTES / 4];
    uint32_t seq;
    unsigned int i;
    if (!io || !io->write_word || !io->read_word || !io->barrier || !a)
        return -1;
    /* Copy object representation without aliasing through uint32_t*. */
    __builtin_memcpy(words, &a->record, sizeof(words));
    seq = io->read_word(io->ctx, 0);
    if (seq & 1u) return -1;
    io->write_word(io->ctx, 0, seq + 1u);
    io->barrier(io->ctx);
    for (i = 1; i < NPU_PROFILER_RECORD_BYTES / 4; i++)
        io->write_word(io->ctx, i, words[i]);
    io->barrier(io->ctx);
    io->write_word(io->ctx, 0, seq + 2u);
    io->barrier(io->ctx);
    return 0;
}

/* Bounded retries belong to the caller. Output is unchanged on failure.
 * This is a transport-independent reader, not direct Linux MMIO code.
 */
static inline int npu_profiler_snapshot(const struct npu_profiler_io *io,
    struct npu_profiler_record *out)
{
    uint32_t words[NPU_PROFILER_RECORD_BYTES / 4], last;
    struct npu_profiler_record tmp;
    unsigned int i;
    if (!io || !io->read_word || !io->barrier || !out)
        return -1;
    words[0] = io->read_word(io->ctx, 0);
    if (words[0] & 1u) return -1;
    io->barrier(io->ctx);
    for (i = 1; i < NPU_PROFILER_RECORD_BYTES / 4; i++)
        words[i] = io->read_word(io->ctx, i);
    io->barrier(io->ctx);
    last = io->read_word(io->ctx, 0);
    if (last != words[0] || (last & 1u)) return -1;
    __builtin_memcpy(&tmp, words, sizeof(tmp));
    if (tmp.magic != NPU_PROFILER_MAGIC ||
        tmp.version != NPU_PROFILER_VERSION ||
        tmp.record_bytes != NPU_PROFILER_RECORD_BYTES ||
        tmp.hart < 4 || tmp.hart > 6 ||
        tmp.queue_high_water > tmp.queue_capacity)
        return -1;
    *out = tmp;
    return 0;
}
#endif

#ifndef PONWRT_NPU_TASK_QUEUE_H
#define PONWRT_NPU_TASK_QUEUE_H
#include <stdint.h>

#define NPU_TASK_CAPACITY 16u
#define NPU_TASK_BYTES 2048u
#define NPU_TASK_WORDS (NPU_TASK_BYTES / 4u)
#define NPU_TASK_STRIDE (4u + NPU_TASK_WORDS)
#define NPU_TASK_QUEUE_WORDS (2u + NPU_TASK_CAPACITY * NPU_TASK_STRIDE)

/* Candidate SPSC protocol. Each direction needs its own queue.
 * Word 0 is producer head, word 1 consumer tail. Reset only while
 * both endpoints are stopped; generation is managed out of band.
 * Transport must implement aligned LE word access and cross-core
 * ordering/visibility, including any necessary cache maintenance.
 */
struct npu_task_io {
    void *ctx;
    uint32_t (*read)(void *, unsigned int);
    void (*write)(void *, unsigned int, uint32_t);
    void (*barrier)(void *);
};

struct npu_task {
    uint32_t id, kind, generation, length;
    uint8_t data[NPU_TASK_BYTES];
};

enum npu_task_result {
    NPU_TASK_OK = 0,
    NPU_TASK_AGAIN = 1,
    NPU_TASK_INVALID = -1,
    NPU_TASK_CORRUPT = -2
};

static inline int npu_task_push(const struct npu_task_io *io,
                               const struct npu_task *t)
{
    uint32_t head, tail, used, v;
    unsigned int base, i, b;
    if (!io || !io->read || !io->write || !io->barrier || !t ||
        !t->length || t->length > NPU_TASK_BYTES)
        return NPU_TASK_INVALID;
    head = io->read(io->ctx, 0);
    tail = io->read(io->ctx, 1);
    used = head - tail;
    if (used > NPU_TASK_CAPACITY) return NPU_TASK_CORRUPT;
    if (used == NPU_TASK_CAPACITY) return NPU_TASK_AGAIN;
    io->barrier(io->ctx);
    base = 2u + (head % NPU_TASK_CAPACITY) * NPU_TASK_STRIDE;
    io->write(io->ctx, base, t->id);
    io->write(io->ctx, base + 1u, t->kind);
    io->write(io->ctx, base + 2u, t->generation);
    io->write(io->ctx, base + 3u, t->length);
    for (i = 0; i < (t->length + 3u) / 4u; i++) {
        v = 0;
        for (b = 0; b < 4u && i * 4u + b < t->length; b++)
            v |= (uint32_t)t->data[i * 4u + b] << (8u * b);
        io->write(io->ctx, base + 4u + i, v);
    }
    io->barrier(io->ctx);
    io->write(io->ctx, 0, head + 1u);
    return NPU_TASK_OK;
}

/* Offline dispatch model for independent tasks only. One producer owns
 * next and all three queues (indices 0..2 map to cores 4..6). The caller
 * supplies an explicit core mask and a common generation. No core discovery
 * or activation. Preserve cursor and output on backpressure or corruption.
 */
static inline int npu_task_dispatch(const struct npu_task_io queues[3],
                                    unsigned int mask, unsigned int *next,
                                    const struct npu_task *task,
                                    unsigned int *core)
{
    unsigned int i, best = 3;
    uint32_t min_depth = NPU_TASK_CAPACITY;
    int ret;

    if (!queues || !next || *next >= 3 || !core || core == next ||
        !mask || (mask & ~0x70u) || !task || !task->length ||
        task->length > NPU_TASK_BYTES)
        return NPU_TASK_INVALID;

    for (i = 0; i < 3; i++) {
        unsigned int index = (*next + i) % 3;
        const struct npu_task_io *io = &queues[index];
        uint32_t depth;

        if (!(mask & (1u << (4 + index)))) continue;
        if (!io->read || !io->write || !io->barrier)
            return NPU_TASK_INVALID;
        depth = io->read(io->ctx, 0);
        depth -= io->read(io->ctx, 1);
        if (depth > NPU_TASK_CAPACITY) return NPU_TASK_CORRUPT;
        if (depth < min_depth) {
            best = index;
            min_depth = depth;
        }
    }
    if (best == 3) return NPU_TASK_AGAIN;
    ret = npu_task_push(&queues[best], task);
    if (ret == NPU_TASK_OK) {
        *next = (best + 1) % 3;
        *core = best + 4;
    }
    return ret;
}

static inline int npu_task_pop(const struct npu_task_io *io,
                              uint32_t generation, struct npu_task *t)
{
    uint32_t head, tail, used, len, v, gen;
    unsigned int base, i, b;
    if (!io || !io->read || !io->write || !io->barrier || !t)
        return NPU_TASK_INVALID;
    tail = io->read(io->ctx, 1);
    head = io->read(io->ctx, 0);
    used = head - tail;
    if (used > NPU_TASK_CAPACITY) return NPU_TASK_CORRUPT;
    if (!used) return NPU_TASK_AGAIN;
    io->barrier(io->ctx);
    base = 2u + (tail % NPU_TASK_CAPACITY) * NPU_TASK_STRIDE;
    gen = io->read(io->ctx, base + 2u);
    len = io->read(io->ctx, base + 3u);
    /* Fail closed on corrupt/stale records; supervisor must stop/reset. */
    if (gen != generation || !len || len > NPU_TASK_BYTES)
        return NPU_TASK_CORRUPT;
    t->id = io->read(io->ctx, base);
    t->kind = io->read(io->ctx, base + 1u);
    t->generation = gen;
    t->length = len;
    for (i = 0; i < (len + 3u) / 4u; i++) {
        v = io->read(io->ctx, base + 4u + i);
        for (b = 0; b < 4u && i * 4u + b < len; b++)
            t->data[i * 4u + b] = (uint8_t)(v >> (8u * b));
    }
    io->barrier(io->ctx);
    io->write(io->ctx, 1, tail + 1u);
    return NPU_TASK_OK;
}
#endif

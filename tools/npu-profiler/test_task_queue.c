#include "npu_task_queue.h"
#include <assert.h>
#include <string.h>

struct fixture { uint32_t words[NPU_TASK_QUEUE_WORDS]; };
static uint32_t rd(void *ctx, unsigned int n)
{
    assert(n < NPU_TASK_QUEUE_WORDS);
    return ((struct fixture *)ctx)->words[n];
}
static void wr(void *ctx, unsigned int n, uint32_t v)
{
    assert(n < NPU_TASK_QUEUE_WORDS);
    ((struct fixture *)ctx)->words[n] = v;
}
static void fence(void *ctx) { (void)ctx; }

int main(void)
{
    struct fixture f = {0};
    struct npu_task_io io = { &f, rd, wr, fence };
    struct npu_task in = { .kind = 1, .generation = 7, .length = 2047 };
    struct npu_task out = {0};
    unsigned int i;
    for (i = 0; i < in.length; i++) in.data[i] = (uint8_t)i;
    assert(npu_task_pop(&io, 7, &out) == NPU_TASK_AGAIN);
    /* Exercise the 32-bit index wrap while filling and draining. */
    f.words[0] = f.words[1] = UINT32_MAX - 3u;
    for (i = 0; i < NPU_TASK_CAPACITY; i++) {
        in.id = i;
        assert(npu_task_push(&io, &in) == NPU_TASK_OK);
    }
    assert(npu_task_push(&io, &in) == NPU_TASK_AGAIN);
    for (i = 0; i < NPU_TASK_CAPACITY; i++) {
        assert(npu_task_pop(&io, 7, &out) == NPU_TASK_OK);
        assert(out.id == i && out.kind == in.kind && out.length == in.length);
        assert(out.generation == 7);
        assert(memcmp(out.data, in.data, in.length) == 0);
    }
    assert(npu_task_pop(&io, 7, &out) == NPU_TASK_AGAIN);
    in.length = NPU_TASK_BYTES + 1u;
    assert(npu_task_push(&io, &in) == NPU_TASK_INVALID);
    in.length = 0;
    assert(npu_task_push(&io, &in) == NPU_TASK_INVALID);
    in.length = 1;
    assert(npu_task_push(&io, &in) == NPU_TASK_OK);
    assert(npu_task_pop(&io, 8, &out) == NPU_TASK_CORRUPT);
    assert(npu_task_pop(&io, 7, &out) == NPU_TASK_OK);
    f.words[0] = f.words[1] + NPU_TASK_CAPACITY + 1u;
    assert(npu_task_pop(&io, 7, &out) == NPU_TASK_CORRUPT);
    assert(npu_task_push(&io, &in) == NPU_TASK_CORRUPT);
    return 0;
}

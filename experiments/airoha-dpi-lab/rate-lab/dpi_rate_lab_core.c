// SPDX-License-Identifier: GPL-2.0-or-later
#include "dpi_rate_lab.h"
#ifdef DPI_RATE_LAB_USER
#include <pthread.h>
#include <string.h>
#include <errno.h>
#include <stdint.h>
#define RATE_MAX64 UINT64_MAX
static pthread_mutex_t rate_lock = PTHREAD_MUTEX_INITIALIZER;
#define RATE_LOCK() pthread_mutex_lock(&rate_lock)
#define RATE_UNLOCK() pthread_mutex_unlock(&rate_lock)
#else
#include <linux/errno.h>
#include <linux/string.h>
#include <linux/spinlock.h>
#include <linux/limits.h>
#include <linux/math64.h>
#include <linux/module.h>
#define RATE_MAX64 U64_MAX
static DEFINE_SPINLOCK(rate_lock);
#define RATE_LOCK() spin_lock_bh(&rate_lock)
#define RATE_UNLOCK() spin_unlock_bh(&rate_lock)
#endif

struct dpi_rate_entry {
	char id[DPI_RATE_ID_LEN];
	struct dpi_rate_bucket buckets[DPI_RATE_DIRS];
};
static struct dpi_rate_entry entries[DPI_RATE_RULE_CAP];

static bool valid(const char *id, enum dpi_rate_dir dir)
{
	return id && id[0] && strnlen(id, DPI_RATE_ID_LEN) < DPI_RATE_ID_LEN &&
	       (unsigned int)dir < DPI_RATE_DIRS;
}

/* Must hold rate_lock; compare the complete ID, not an app slot or hash. */
static struct dpi_rate_entry *find(const char *id, struct dpi_rate_entry **empty)
{
	unsigned int i;
	*empty = NULL;
	for (i = 0; i < DPI_RATE_RULE_CAP; i++) {
		if (!entries[i].id[0]) {
			if (!*empty)
				*empty = &entries[i];
		} else if (!strcmp(entries[i].id, id)) {
			return &entries[i];
		}
	}
	return NULL;
}

static u64 quotient(u64 a, u64 b)
{
#ifdef DPI_RATE_LAB_USER
	return a / b;
#else
	return div64_u64(a, b);
#endif
}

static u64 sat_add(u64 a, u64 b)
{
	return b > RATE_MAX64 - a ? RATE_MAX64 : a + b;
}

int dpi_rate_configure(const char *id, enum dpi_rate_dir dir, u64 bytes_ps,
		       u32 burst, u64 now)
{
	struct dpi_rate_entry *e, *empty;
	struct dpi_rate_bucket *b;
	int ret = 0;

	if (!valid(id, dir) || bytes_ps > DPI_RATE_MAX_BPS ||
	    burst > DPI_RATE_MAX_BURST || (!!bytes_ps != !!burst))
		return -EINVAL;
	RATE_LOCK();
	e = find(id, &empty);
	if (!e) {
		if (!bytes_ps)
			goto out;
		if (!empty) {
			ret = -ENOSPC;
			goto out;
		}
		e = empty;
		memset(e, 0, sizeof(*e));
		memcpy(e->id, id, strlen(id) + 1);
	}
	b = &e->buckets[dir];
	/* Idempotent reapplication does not refill or reset statistics. */
	if (b->bytes_ps == bytes_ps && b->cap == (u64)burst * DPI_RATE_NS)
		goto out;
	memset(b, 0, sizeof(*b));
	b->bytes_ps = bytes_ps;
	b->cap = (u64)burst * DPI_RATE_NS;
	b->credit = b->cap;
	b->last_ns = now;
	if (!e->buckets[DPI_RATE_UP].bytes_ps && !e->buckets[DPI_RATE_DOWN].bytes_ps)
		memset(e, 0, sizeof(*e));
out:
	RATE_UNLOCK();
	return ret;
}

static bool take(struct dpi_rate_bucket *b, u64 charge, u64 now)
{
	u64 elapsed, gap, cost;
	/* Fixed point nano-bytes preserves fractional credits; scale
	 * multiplication only when mathematically bounded by the gap.
	 */
	if (now > b->last_ns) {
		elapsed = now - b->last_ns;
		gap = b->cap - b->credit;
		if (elapsed > quotient(gap, b->bytes_ps))
			b->credit = b->cap;
		else
			b->credit += elapsed * b->bytes_ps;
		b->last_ns = now;
	}
	if (charge > quotient(b->cap, DPI_RATE_NS))
		return false;
	cost = charge * DPI_RATE_NS;
	if (cost > b->credit)
		return false;
	b->credit -= cost;
	return true;
}

enum dpi_rate_decision dpi_rate_check(const char *id, enum dpi_rate_dir dir,
				     u64 charge, u64 now)
{
	struct dpi_rate_entry *e, *empty;
	struct dpi_rate_bucket *b;
	enum dpi_rate_decision ret = DPI_RATE_UNCONFIGURED;
	if (!valid(id, dir) || !charge)
		return DPI_RATE_INVALID;
	RATE_LOCK();
	e = find(id, &empty);
	if (!e || !e->buckets[dir].bytes_ps)
		goto out;
	b = &e->buckets[dir];
	if (take(b, charge, now)) {
		b->passed_bytes = sat_add(b->passed_bytes, charge);
		b->passed_pkts = sat_add(b->passed_pkts, 1);
		ret = DPI_RATE_ALLOW;
	} else {
		b->dropped_bytes = sat_add(b->dropped_bytes, charge);
		b->dropped_pkts = sat_add(b->dropped_pkts, 1);
		ret = DPI_RATE_DROP;
	}
out:
	RATE_UNLOCK();
	return ret;
}

int dpi_rate_snapshot(const char *id, enum dpi_rate_dir dir, struct dpi_rate_bucket *out)
{
	struct dpi_rate_entry *e, *empty;
	int ret = -ENOENT;
	if (!out || !valid(id, dir))
		return -EINVAL;
	RATE_LOCK();
	e = find(id, &empty);
	if (e && e->buckets[dir].bytes_ps) {
		*out = e->buckets[dir];
		ret = 0;
	}
	RATE_UNLOCK();
	return ret;
}

/* Metadata must already validate plain, non-encapsulated L3 TCP/UDP.
 * Repeated IP/L4 headers are included; Ethernet framing is not.
 */
int dpi_rate_charge_metadata(u32 len, u32 hdr, u32 gso_size, u32 reported_segs,
			     bool dodgy, u64 *charge)
{
	u64 payload, segs;
	if (!charge || !len)
		return -EINVAL;
	*charge = 0;
	if (!gso_size) {
		if (hdr || reported_segs || dodgy)
			return -EINVAL;
		*charge = len;
		return 0;
	}
	if (!hdr || hdr >= len)
		return -EINVAL;
	payload = len - hdr;
	segs = quotient(payload + gso_size - 1, gso_size);
	/* For DODGY inputs rederive segment count; ordinary metadata must
	 * agree. Bound segment count to the kernel's 16-bit GSO field.
	 */
	if (!segs || segs > 65535 || (!dodgy && reported_segs != segs))
		return -EINVAL;
	*charge = (u64)len + (segs - 1) * hdr;
	return 0;
}

#if !defined(DPI_RATE_LAB_USER) && !defined(DPI_RATE_SHADOW)
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Offline DPI rate backend experiment, no hooks or activation interface");
#endif

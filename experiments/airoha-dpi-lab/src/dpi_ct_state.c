// SPDX-License-Identifier: GPL-2.0-or-later
/*
 * AN7581 private per-connection state. Never read/write the shared CT mark.
 * A connection can outlive the classifier flow cache; keep blocked state
 * through cache eviction, and never recycle state to a reused five-tuple.
 */
#include <linux/hashtable.h>
#include <linux/slab.h>
#include <net/netfilter/nf_conntrack.h>
#include "rtl9617c-dpi.h"

#define DPI_CT_STATE_HASH_BITS 12
#define DPI_CT_STATE_CAP 16384U
struct dpi_ct_state {
	struct hlist_node node;
	struct nf_conn *ct;
	u32 bits;
};
static DEFINE_HASHTABLE(dpi_ct_state_ht, DPI_CT_STATE_HASH_BITS);
static DEFINE_SPINLOCK(dpi_ct_state_lock);
static u32 dpi_ct_state_count;
static atomic64_t dpi_ct_state_rejected = ATOMIC64_INIT(0);

/* Caller holds state lock. Hash exact pointer with a retained reference. */
static struct dpi_ct_state *dpi_ct_state_find_locked(const struct nf_conn *ct)
{
	struct dpi_ct_state *st;
	hash_for_each_possible(dpi_ct_state_ht, st, node, (unsigned long)ct) {
		if (st->ct == ct)
			return st;
	}
	return NULL;
}

/* Called only with a packet/proc/flow reference to a live CT. Lock order:
 * dpi_flow_lock -> dpi_ct_state_lock; never acquire flow lock here.
 */
bool dpi_ct_state_admit(struct nf_conn *ct, u32 *bits)
{
	struct dpi_ct_state *st;
	bool ok = false;

	*bits = 0;
	if (!dpi_ct_supported_zone(ct) || nf_ct_is_dying(ct))
		return false;

	spin_lock_bh(&dpi_ct_state_lock);
	if (nf_ct_is_dying(ct))
		goto out;
	st = dpi_ct_state_find_locked(ct);
	if (!st) {
		/* Do not evict live connections, including those blocked in a
		 * prior flow-cache entry. Bound memory and reject admission.
		 */
		if (dpi_ct_state_count >= DPI_CT_STATE_CAP)
			goto out;
		st = kzalloc(sizeof(*st), GFP_ATOMIC);
		if (!st)
			goto out;
		nf_conntrack_get(&ct->ct_general);
		st->ct = ct;
		hash_add(dpi_ct_state_ht, &st->node, (unsigned long)ct);
		dpi_ct_state_count++;
	}
	*bits = st->bits;
	ok = true;
out:
	spin_unlock_bh(&dpi_ct_state_lock);
	if (!ok)
		atomic64_inc(&dpi_ct_state_rejected);
	return ok;
}

/* No allocation on updates. Packet and manual paths admit before use. */
void dpi_ct_mark_update(struct nf_conn *ct, u32 set_bits, u32 clear_bits)
{
	struct dpi_ct_state *st;

	if (!dpi_ct_supported_zone(ct) || nf_ct_is_dying(ct))
		return;
	spin_lock_bh(&dpi_ct_state_lock);
	st = dpi_ct_state_find_locked(ct);
	if (st && !nf_ct_is_dying(ct))
		st->bits = (st->bits & ~(clear_bits & DPI_MARK_MASK)) |
			   (set_bits & DPI_MARK_MASK);
	spin_unlock_bh(&dpi_ct_state_lock);
}

/* Called under the existing flow/rules transition lock. Sweep only our
 * entries instead of taking netfilter bucket locks or touching other marks.
 */
void dpi_ct_state_sweep(u8 epoch, bool keep_blocked, bool clear_done)
{
	struct dpi_ct_state *st;
	unsigned int bkt;
	spin_lock_bh(&dpi_ct_state_lock);
	hash_for_each(dpi_ct_state_ht, bkt, st, node) {
		if (dpi_ct_is_blocked_mark(st->bits)) {
			/* An evicted flow lost its classification evidence. A partial
			 * removal cannot prove it is now allowed. Restamp unresolved
			 * blocks (including epoch wrap) until ALL blocking policies
			 * are removed or the CT is explicitly re-evaluated/replaced.
			 */
			st->bits &= ~DPI_MARK_BLOCKED_MASK;
			if (keep_blocked)
				st->bits |= DPI_MARK_BLOCKED_VAL(epoch);
		}
		if (clear_done)
			st->bits &= ~DPI_MARK_DONE;
	}
	spin_unlock_bh(&dpi_ct_state_lock);
}

static bool dpi_ct_state_reapable(const struct nf_conn *ct)
{
	/* An unconfirmed CT cannot become confirmed after only our ref remains:
	 * it is not reachable from the confirmed tuple table, and there is no
	 * packet/flow/proc ref left to confirm it. Never age out a live CT.
	 */
	return nf_ct_is_dying(ct) ||
		(!nf_ct_is_confirmed(ct) && refcount_read(&ct->ct_general.use) == 1);
}

void dpi_ct_state_reap(bool all)
{
	HLIST_HEAD(dead);
	struct dpi_ct_state *st;
	struct hlist_node *tmp;
	unsigned int bkt;

	spin_lock_bh(&dpi_ct_state_lock);
	hash_for_each_safe(dpi_ct_state_ht, bkt, tmp, st, node) {
		if (!all && !dpi_ct_state_reapable(st->ct))
			continue;
		hash_del(&st->node);
		hlist_add_head(&st->node, &dead);
		dpi_ct_state_count--;
	}
	spin_unlock_bh(&dpi_ct_state_lock);
	/* Drop CT references outside lock. Hooks/proc/GC quiesced on all=true. */
	hlist_for_each_entry_safe(st, tmp, &dead, node) {
		hlist_del(&st->node);
		nf_ct_put(st->ct);
		kfree(st);
	}
}

u32 dpi_ct_state_entries(void)
{
	return READ_ONCE(dpi_ct_state_count);
}

u64 dpi_ct_state_dropped_admissions(void)
{
	return atomic64_read(&dpi_ct_state_rejected);
}

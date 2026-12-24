// SPDX-License-Identifier: GPL-2.0-or-later
/* Independent build only. No enforcement verdict or network mutation. */
#include <linux/module.h>
#include <linux/ktime.h>
#include <linux/seq_file.h>
#include <linux/netdevice.h>
#include <linux/netfilter.h>
#include <net/net_namespace.h>
#ifdef DPI_RATE_VETH_TEST
#include <net/rtnetlink.h>
#endif
#include <net/netfilter/nf_conntrack.h>
#include "rtl9617c-dpi.h"
#include "dpi_rate_lab.h"
#include "dpi_rate_shadow.h"

static char shadow_app[DPI_RATE_ID_LEN];
static char shadow_lan[IFNAMSIZ];
static char shadow_wan[IFNAMSIZ];
static unsigned long long shadow_up_bytes_ps, shadow_down_bytes_ps;
static unsigned int shadow_burst;
static bool shadow_enabled;
#ifdef DPI_RATE_VETH_TEST
static bool shadow_enforce_veth;
module_param(shadow_enforce_veth, bool, 0444);
static atomic64_t real_drops = ATOMIC64_INIT(0);
#endif
module_param_string(shadow_app, shadow_app, sizeof(shadow_app), 0444);
module_param_string(shadow_lan, shadow_lan, sizeof(shadow_lan), 0444);
module_param_string(shadow_wan, shadow_wan, sizeof(shadow_wan), 0444);
module_param(shadow_up_bytes_ps, ullong, 0444);
module_param(shadow_down_bytes_ps, ullong, 0444);
module_param(shadow_burst, uint, 0444);

static atomic64_t seen = ATOMIC64_INIT(0);
static atomic64_t unknown_dir = ATOMIC64_INIT(0);
static atomic64_t unknown_id = ATOMIC64_INIT(0);
static atomic64_t other_app = ATOMIC64_INIT(0);
static atomic64_t bad_charge = ATOMIC64_INIT(0);
static atomic64_t no_bucket = ATOMIC64_INIT(0);
static atomic64_t invalid = ATOMIC64_INIT(0);

/* An explicit exact interface pair, not a guess from interface prefix,
 * bridge flag, or conntrack ORIGINAL/REPLY (which flips under DNAT).
 * Anything else, including bridge-to-bridge or an unrelated VLAN/VPN,
 * remains unmeasured. Rename/route changes require a fresh lab setup.
 */
static int shadow_dir(const char *in, const char *out)
{
	if (!in || !out)
		return -1;
	if (!strcmp(in, shadow_lan) && !strcmp(out, shadow_wan))
		return DPI_RATE_UP;
	if (!strcmp(in, shadow_wan) && !strcmp(out, shadow_lan))
		return DPI_RATE_DOWN;
	return -1;
}

int dpi_rate_shadow_init(void)
{
	u64 now = ktime_get_ns();
	int ret;
#ifdef DPI_RATE_VETH_TEST
	/* Never enable enforcement for arbitrary names or physical interfaces. */
	if (shadow_enforce_veth && (strcmp(shadow_lan, "dlab24l") ||
	    strcmp(shadow_wan, "dlab24r")))
		return -EINVAL;
#endif
	if (!shadow_app[0] && !shadow_lan[0] && !shadow_wan[0] &&
	    !shadow_up_bytes_ps && !shadow_down_bytes_ps && !shadow_burst)
		return 0;
	if (!shadow_app[0] || !shadow_lan[0] || !shadow_wan[0] ||
	    !strcmp(shadow_lan, shadow_wan) || !shadow_burst ||
	    (!shadow_up_bytes_ps && !shadow_down_bytes_ps))
		return -EINVAL;
	if (shadow_up_bytes_ps) {
		ret = dpi_rate_configure(shadow_app, DPI_RATE_UP, shadow_up_bytes_ps,
					 shadow_burst, now);
		if (ret)
			return ret;
	}
	if (shadow_down_bytes_ps) {
		ret = dpi_rate_configure(shadow_app, DPI_RATE_DOWN, shadow_down_bytes_ps,
					 shadow_burst, now);
		if (ret)
			return ret;
	}
	shadow_enabled = true;
	return 0;
}

bool dpi_rate_shadow_observe(struct sk_buff *skb, const struct nf_hook_state *state, u32 gen)
{
	enum ip_conntrack_info ctinfo;
	struct nf_conn *ct;
	char id[DPI_APP_ID_LEN];
	u8 source;
	u64 charge;
	int dir;
	enum dpi_rate_decision decision;

	if (!shadow_enabled)
		return false;
	atomic64_inc(&seen);
	if (!state || state->net != &init_net || !state->in || !state->out ||
	    (dir = shadow_dir(state->in->name, state->out->name)) < 0) {
		atomic64_inc(&unknown_dir);
		return false;
	}
	ct = nf_ct_get(skb, &ctinfo);
	if (!ct || ctinfo == IP_CT_UNTRACKED ||
	    !dpi_ct_identity_get(ct, gen, id, &source)) {
		atomic64_inc(&unknown_id);
		return false;
	}
	if (strcmp(id, shadow_app)) {
		atomic64_inc(&other_app);
		return false;
	}
	if (dpi_rate_charge_l3(skb, &charge)) {
		atomic64_inc(&bad_charge);
		return false;
	}
	decision = dpi_rate_check(id, dir, charge, ktime_get_ns());
	if (decision == DPI_RATE_UNCONFIGURED)
		atomic64_inc(&no_bucket);
	else if (decision == DPI_RATE_INVALID)
		atomic64_inc(&invalid);
#ifdef DPI_RATE_VETH_TEST
	/* Enforce solely on the two explicitly named synthetic veths.
	 * Names alone are not sufficient: confirm actual rtnl link kind.
	 * Never permit this path in the production/shadow APK.
	 */
	if (decision == DPI_RATE_DROP && shadow_enforce_veth &&
	    state->in->rtnl_link_ops && state->out->rtnl_link_ops &&
	    !strcmp(state->in->rtnl_link_ops->kind, "veth") &&
	    !strcmp(state->out->rtnl_link_ops->kind, "veth")) {
		atomic64_inc(&real_drops);
		return true;
	}
#endif
	return false;
}

void dpi_rate_shadow_stats(struct seq_file *m)
{
	unsigned int dir;
	seq_printf(m, "rate_shadow_enabled=%u\n", shadow_enabled);
#ifdef DPI_RATE_VETH_TEST
	seq_printf(m, "rate_shadow_veth_enforcement=%u\n", shadow_enforce_veth);
	seq_printf(m, "rate_shadow_enforced_skbs=%lld\n", atomic64_read(&real_drops));
#endif
	if (!shadow_enabled)
		return;
	seq_printf(m, "rate_shadow_app=%s\n", shadow_app);
	seq_printf(m, "rate_shadow_lan=%s\n", shadow_lan);
	seq_printf(m, "rate_shadow_wan=%s\n", shadow_wan);
	seq_printf(m, "rate_shadow_seen=%lld\n", atomic64_read(&seen));
	seq_printf(m, "rate_shadow_unknown_direction=%lld\n", atomic64_read(&unknown_dir));
	seq_printf(m, "rate_shadow_unknown_identity=%lld\n", atomic64_read(&unknown_id));
	seq_printf(m, "rate_shadow_other_app=%lld\n", atomic64_read(&other_app));
	seq_printf(m, "rate_shadow_invalid_gso=%lld\n", atomic64_read(&bad_charge));
	seq_printf(m, "rate_shadow_unconfigured_direction=%lld\n", atomic64_read(&no_bucket));
	seq_printf(m, "rate_shadow_invalid_decision=%lld\n", atomic64_read(&invalid));
	for (dir = 0; dir < DPI_RATE_DIRS; dir++) {
		struct dpi_rate_bucket b;
		const char *name = dir == DPI_RATE_UP ? "up" : "down";
		if (dpi_rate_snapshot(shadow_app, dir, &b))
			continue;
		seq_printf(m, "rate_shadow_%s_would_pass_bytes=%llu\n", name, b.passed_bytes);
		seq_printf(m, "rate_shadow_%s_would_drop_bytes=%llu\n", name, b.dropped_bytes);
		seq_printf(m, "rate_shadow_%s_would_pass_skbs=%llu\n", name, b.passed_pkts);
		seq_printf(m, "rate_shadow_%s_would_drop_skbs=%llu\n", name, b.dropped_pkts);
	}
}

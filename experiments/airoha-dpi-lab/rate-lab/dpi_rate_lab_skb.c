// SPDX-License-Identifier: GPL-2.0-or-later
#include <linux/skbuff.h>
#include <linux/tcp.h>
#include <linux/udp.h>
#include <linux/ip.h>
#include <linux/ipv6.h>
#include <linux/errno.h>
#include "dpi_rate_lab.h"

/* This helper is valid only for a forwarded IP skb with data at L3.
 * Fail explicitly on unsupported metadata; never silently undercharge.
 */
int dpi_rate_charge_l3(const struct sk_buff *skb, u64 *charge)
{
	const struct skb_shared_info *sh;
	u32 type, base, hdr;
	int off;
	if (!skb || !charge || skb_network_offset(skb) != 0)
		return -EINVAL;
	if (!skb_is_gso(skb))
		return dpi_rate_charge_metadata(skb->len, 0, 0, 0, false, charge);
	if (skb->encapsulation || !skb_transport_header_was_set(skb))
		return -EOPNOTSUPP;
	sh = skb_shinfo(skb);
	type = sh->gso_type;
	base = type & (SKB_GSO_TCPV4 | SKB_GSO_TCPV6 | SKB_GSO_UDP_L4);
	off = skb_transport_offset(skb);
	if (off <= 0 || (u32)off >= skb->len)
		return -EINVAL;
	switch (base) {
	case SKB_GSO_TCPV4:
	case SKB_GSO_TCPV6: {
		struct tcphdr tmp;
		const struct tcphdr *th;
		u32 allowed = base | SKB_GSO_DODGY | SKB_GSO_TCP_ECN |
			      SKB_GSO_TCP_ACCECN | SKB_GSO_TCP_FIXEDID |
			      __SKB_GSO_TCP_FIXEDID;
		if (type & ~allowed)
			return -EOPNOTSUPP;
		th = skb_header_pointer(skb, off, sizeof(tmp), &tmp);
		if (!th || th->doff < 5)
			return -EINVAL;
		hdr = (u32)off + (u32)th->doff * 4;
		break;
	}
	case SKB_GSO_UDP_L4: {
		struct udphdr tmp;
		if (type & ~(base | SKB_GSO_DODGY))
			return -EOPNOTSUPP;
		if (!skb_header_pointer(skb, off, sizeof(tmp), &tmp))
			return -EINVAL;
		hdr = (u32)off + sizeof(tmp);
		break;
	}
	default:
		return -EOPNOTSUPP;
	}
	return dpi_rate_charge_metadata(skb->len, hdr, sh->gso_size,
					sh->gso_segs, !!(type & SKB_GSO_DODGY), charge);
}

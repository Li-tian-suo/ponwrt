// SPDX-License-Identifier: GPL-2.0-or-later
#ifndef DPI_RATE_SHADOW_H
#define DPI_RATE_SHADOW_H
struct seq_file;
struct sk_buff;
struct nf_hook_state;
int dpi_rate_shadow_init(void);
void dpi_rate_shadow_observe(struct sk_buff *skb, const struct nf_hook_state *state, u32 gen);
void dpi_rate_shadow_stats(struct seq_file *m);
#endif

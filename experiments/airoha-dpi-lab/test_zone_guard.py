#!/usr/bin/env python3
"""Compile the actual zone guard with Linux 6.18 zone-id direction semantics."""
import pathlib, re, subprocess, tempfile
p=pathlib.Path(__file__).parent
s=(p/"src/dpi_main.c").read_text()
guard=re.search(r"static bool dpi_ct_supported_zone\(.*?\n\}",s,re.S).group(0)
assert "nf_ct_zone_id(zone, IP_CT_DIR_ORIGINAL)" in guard
assert "nf_ct_zone_id(zone, IP_CT_DIR_REPLY)" in guard
for signature in ["static unsigned int dpi_forward_hook", "static unsigned int dpi_dns_local_in_hook", "static int dpi_ct_rebind_sweep_cb", "void dpi_ct_mark_update"]:
    a=s.index(signature); b=s.index("\n}",a)
    assert "dpi_ct_supported_zone(ct)" in s[a:b],signature
mock=r"""
#include <stdbool.h>
#include <assert.h>
#include <stddef.h>
#define NF_CT_DEFAULT_ZONE_ID 0
enum {IP_CT_DIR_ORIGINAL, IP_CT_DIR_REPLY};
struct net { int v; };
static struct net init_net, other_net;
struct nf_conntrack_zone { unsigned id, dir; };
struct nf_conn { const struct net *net; struct nf_conntrack_zone zone; };
static const struct net *nf_ct_net(const struct nf_conn *ct) { return ct->net; }
static const struct nf_conntrack_zone *nf_ct_zone(const struct nf_conn *ct) { return &ct->zone; }
static unsigned nf_ct_zone_id(const struct nf_conntrack_zone *zone, unsigned dir) {
    return zone->dir & (1 << dir) ? zone->id : NF_CT_DEFAULT_ZONE_ID;
}
"""
main=r"""
int main(void) {
 struct nf_conn c={ &init_net, {0,3} };
 assert(!dpi_ct_supported_zone(NULL));
 assert(dpi_ct_supported_zone(&c));
 c.net=&other_net; assert(!dpi_ct_supported_zone(&c)); c.net=&init_net;
 c.zone.id=9; c.zone.dir=1; assert(!dpi_ct_supported_zone(&c));
 c.zone.dir=2; assert(!dpi_ct_supported_zone(&c));
 c.zone.dir=3; assert(!dpi_ct_supported_zone(&c));
 c.zone.id=0; c.zone.dir=1; assert(dpi_ct_supported_zone(&c));
 c.zone.dir=2; assert(dpi_ct_supported_zone(&c));
 c.zone.dir=3; assert(dpi_ct_supported_zone(&c));
 return 0;
}
"""
with tempfile.TemporaryDirectory(prefix="an7581-zone-") as d:
    f=pathlib.Path(d)/"guard.c"; f.write_text(mock+guard+main)
    exe=pathlib.Path(d)/"guard"
    subprocess.run(["cc","-std=c11","-Wall","-Wextra","-Werror",str(f),"-o",str(exe)],check=True)
    subprocess.run([str(exe)],check=True)
print("9 zone guard cases + 4 call-site checks PASS")

#!/usr/bin/env python3
"""Extract the real CT identity guards and exercise tuple reuse and eviction."""
import pathlib,re,subprocess,tempfile
p=pathlib.Path(__file__).parent
s=(p/'src/dpi_main.c').read_text()
def grab(name):
    return re.search(r"(?:static )?(?:struct dpi_flow_entry \*|bool |void )"+name+r"\(.*?\n\}",s,re.S).group(0)
# Strip the forward declaration before extraction.
s=s.replace("static void dpi_update_ct_mark_for_flow(const struct dpi_flow_entry *fe,\n\t\t\t\t\tu32 set_bits, u32 clear_bits);","")
fn="\n".join(grab(n) for n in ["dpi_flow_ct_live","dpi_flow_ct_offloaded","dpi_update_ct_mark_for_flow","dpi_flow_lookup_locked"])
# Lifetime source checks: the reference belongs to actual cache entry; reclaim
# only after removal, and unload barriers cover all callbacks.
assert "nf_conntrack_get(&ct->ct_general);" in s and "fe->ct = ct;" in s
assert "nf_ct_put(fe->ct);" in s and "call_rcu(&fe->release_rcu, dpi_flow_free_rcu);" in s
assert "dpi_clear_all_flows();\n\t/* Each cleared flow queued its CT-reference release callback. */\n\trcu_barrier();" in s
assert "dpi_update_ct_mark_by_key" not in s and "nf_conntrack_find_get" not in s
mock=r"""
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <assert.h>
typedef uint32_t u32;
#define IPS_OFFLOAD_BIT 1
struct nf_conn { bool confirmed, dying, supported; unsigned long status; unsigned mark; };
struct dpi_flow_entry { struct nf_conn *ct; };
struct dpi_tuple_key { unsigned unused; };
static struct dpi_flow_entry *cached;
static unsigned removed;
static bool nf_ct_is_confirmed(const struct nf_conn *ct) { return ct->confirmed; }
static bool nf_ct_is_dying(const struct nf_conn *ct) { return ct->dying; }
static bool dpi_ct_supported_zone(const struct nf_conn *ct) { return ct && ct->supported; }
static bool test_bit(unsigned bit, unsigned long *v) {return (*v & (1UL<<bit)) != 0;}
static void dpi_ct_mark_update(struct nf_conn *ct,u32 set,u32 clear){ct->mark=(ct->mark&~clear)|set;}
static struct dpi_flow_entry *dpi_flow_lookup_tuple_locked(const struct dpi_tuple_key *key,u32 hash) {(void)key;(void)hash;return cached;}
static void dpi_flow_remove_locked(struct dpi_flow_entry *fe) {assert(fe==cached);cached=NULL;removed++;}
"""
main=r"""
int main(void){
 struct nf_conn a={true,false,true,0,0x80000000u}, b={true,false,true,0,0};
 struct dpi_flow_entry fe={&a};
 struct dpi_tuple_key key={0};
 cached=&fe;
 assert(dpi_flow_lookup_locked(&key,0,&a)==&fe);
 assert(dpi_flow_lookup_locked(&key,0,&b)==NULL && cached==&fe);
 assert(removed==0 && b.mark==0);
 dpi_update_ct_mark_for_flow(&fe,0,0x80000000u);assert(a.mark==0 && b.mark==0);
 a.dying=true;a.mark=0x80000000u;
 dpi_update_ct_mark_for_flow(&fe,0,0x80000000u);assert(a.mark==0x80000000u);
 assert(!dpi_flow_ct_offloaded(&fe));
 assert(dpi_flow_lookup_locked(&key,0,&b)==NULL && cached==NULL && removed==1);
 a.dying=false;a.confirmed=false;cached=&fe;b.confirmed=false;
 assert(dpi_flow_lookup_locked(&key,0,&b)==NULL && cached==&fe);
 b.confirmed=true;
 assert(dpi_flow_lookup_locked(&key,0,&b)==NULL && cached==NULL && removed==2);
 cached=&fe;b.supported=false;assert(dpi_flow_lookup_locked(&key,0,&b)==NULL && cached==&fe);
 b.supported=true;b.dying=true;assert(dpi_flow_lookup_locked(&key,0,&b)==NULL && cached==&fe);
 a.confirmed=true;a.status=1UL<<IPS_OFFLOAD_BIT;assert(dpi_flow_ct_offloaded(&fe));
 return 0;
}
"""
with tempfile.TemporaryDirectory(prefix='dpi-ct-identity-') as d:
    f=pathlib.Path(d)/'test.c';exe=pathlib.Path(d)/'test';f.write_text(mock+fn+main)
    subprocess.run(['cc','-std=c11','-Wall','-Wextra','-Werror',str(f),'-o',str(exe)],check=True)
    subprocess.run([str(exe)],check=True)
print('11 CT identity/liveness cases and reference/unload source checks PASS')

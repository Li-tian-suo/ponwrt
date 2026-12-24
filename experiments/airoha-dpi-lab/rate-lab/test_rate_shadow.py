#!/usr/bin/env python3
"""Run the actual shadow wrapper code with mocked netfilter/CT/skb objects
and the real host-build token bucket. No kernel hook or network traffic."""
from pathlib import Path
import re, subprocess, tempfile
p=Path(__file__).resolve().parent
src=(p/"dpi_rate_shadow.c").read_text()
src=re.sub(r'^#include.*$', '', src, flags=re.M)
main=(p.parent/"src/dpi_main.c").read_text()
wrapper=main[main.index("static unsigned int dpi_forward_hook("):main.index("static const struct nf_hook_ops")]
assert wrapper.count("dpi_classify_forward(")==1
assert wrapper.count("dpi_rate_shadow_observe(")==1
assert "if (verdict == NF_ACCEPT" in wrapper and "return verdict;" in wrapper
assert wrapper.count("return NF_DROP;")==1
assert "#ifdef DPI_RATE_VETH_TEST\n\t\tif (lab_drop)\n\t\t\treturn NF_DROP;" in wrapper
assert "dpi_rate_shadow_observe" not in main[:main.index("static unsigned int dpi_forward_hook(")]
mock=r"""
#include "dpi_rate_lab.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <errno.h>
#define DPI_APP_ID_LEN 32
#define IFNAMSIZ 16
#define module_param_string(...)
#define module_param(...)
typedef uint8_t u8;
typedef long long atomic64_t;
#define ATOMIC64_INIT(v) (v)
#define atomic64_inc(p) (++*(p))
#define atomic64_read(p) (*(p))
static u64 now=1000;
static u64 ktime_get_ns(void){return now;}
struct net {int id;} init_net, other_net;
struct net_device {char name[IFNAMSIZ];};
struct nf_hook_state {struct net *net;struct net_device *in,*out;};
struct nf_conn {char id[DPI_APP_ID_LEN];u32 gen;};
enum ip_conntrack_info {IP_CT_UNTRACKED, IP_CT_ESTABLISHED, IP_CT_ESTABLISHED_REPLY};
struct sk_buff {struct nf_conn *ct;enum ip_conntrack_info info;u64 bytes;bool valid;};
static struct nf_conn *nf_ct_get(struct sk_buff *s,enum ip_conntrack_info *i){*i=s->info;return s->ct;}
static bool dpi_ct_identity_get(struct nf_conn *ct,u32 gen,char *id,u8 *source){
 if(ct->gen!=gen||!ct->id[0])return false;strcpy(id,ct->id);*source=1;return true;
}
int dpi_rate_charge_l3(const struct sk_buff *s,u64 *out){if(!s->valid)return -EINVAL;*out=s->bytes;return 0;}
struct seq_file {int unused;};
#define seq_printf(...) ((void)0)
"""
tests=r"""
int main(void) {
 struct net_device lan={"br-lan"},wan={"pppoe-wan"},guest={"br-guest"},vpn={"wg0"},other={"pppoe-wan2"};
 struct nf_hook_state st={&init_net,&lan,&wan};
 struct nf_conn ct={"bilibili",1};
 struct sk_buff skb={&ct,IP_CT_ESTABLISHED,600,true};
 struct dpi_rate_bucket b;
 assert(!dpi_rate_shadow_init()&&!shadow_enabled);
 dpi_rate_shadow_observe(&skb,&st,1);assert(seen==0);
 strcpy(shadow_app,"bilibili");strcpy(shadow_lan,"br-lan");
 assert(dpi_rate_shadow_init()==-EINVAL);
 strcpy(shadow_wan,"br-lan"); shadow_up_bytes_ps=1000;shadow_burst=1000;
 assert(dpi_rate_shadow_init()==-EINVAL);
 strcpy(shadow_wan,"pppoe-wan");shadow_down_bytes_ps=2000;
 assert(!dpi_rate_shadow_init()&&shadow_enabled);
 assert(shadow_dir("br-lan","pppoe-wan")==DPI_RATE_UP);
 assert(shadow_dir("pppoe-wan","br-lan")==DPI_RATE_DOWN);
 assert(shadow_dir("br-lan","br-guest")<0);
 assert(shadow_dir("br-lan","pppoe-wan2")<0);
 assert(shadow_dir("wg0","pppoe-wan")<0);
 assert(shadow_dir(NULL,"br-lan")<0);
 dpi_rate_shadow_observe(&skb,&st,1);
 dpi_rate_shadow_observe(&skb,&st,1);
 assert(!dpi_rate_snapshot("bilibili",DPI_RATE_UP,&b)&&b.passed_bytes==600&&b.dropped_bytes==600);
 /* Conntrack REPLY does not decide direction; actual interfaces do. */
 skb.info=IP_CT_ESTABLISHED_REPLY;
 dpi_rate_shadow_observe(&skb,&st,1);
 assert(!dpi_rate_snapshot("bilibili",DPI_RATE_UP,&b)&&b.dropped_bytes==1200);
 skb.info=IP_CT_ESTABLISHED;st.in=&wan;st.out=&lan;
 dpi_rate_shadow_observe(&skb,&st,1);
 assert(!dpi_rate_snapshot("bilibili",DPI_RATE_DOWN,&b)&&b.passed_bytes==600&&b.dropped_bytes==0);
 st.in=&lan;st.out=&guest;dpi_rate_shadow_observe(&skb,&st,1);
 st.out=&vpn;dpi_rate_shadow_observe(&skb,&st,1);
 st.out=&other;dpi_rate_shadow_observe(&skb,&st,1);assert(unknown_dir==3);
 st.out=&wan;st.net=&other_net;dpi_rate_shadow_observe(&skb,&st,1);assert(unknown_dir==4);
 st.net=&init_net;dpi_rate_shadow_observe(&skb,&st,2);assert(unknown_id==1);
 skb.info=IP_CT_UNTRACKED;dpi_rate_shadow_observe(&skb,&st,1);assert(unknown_id==2);
 skb.info=IP_CT_ESTABLISHED;skb.ct=NULL;dpi_rate_shadow_observe(&skb,&st,1);assert(unknown_id==3);
 skb.ct=&ct;strcpy(ct.id,"wechat");dpi_rate_shadow_observe(&skb,&st,1);assert(other_app==1);
 strcpy(ct.id,"bilibili");skb.valid=false;dpi_rate_shadow_observe(&skb,&st,1);assert(bad_charge==1);
 assert(seen==13&&no_bucket==0&&invalid==0);
 assert(!dpi_rate_snapshot("bilibili",DPI_RATE_DOWN,&b)&&b.passed_bytes==600);
 struct seq_file f={0};dpi_rate_shadow_stats(&f);
 puts("shadow direction, generation, identity, GSO and independent bucket mock assertions PASS");
 return 0;
}
"""
with tempfile.TemporaryDirectory() as t:
    c=Path(t)/"shadow.c";c.write_text(mock+src+tests)
    exe=Path(t)/"shadow"
    subprocess.run(["cc","-std=gnu11","-pthread","-fsanitize=undefined",
                    "-DDPI_RATE_LAB_USER","-I",str(p),str(c),str(p/"dpi_rate_lab_core.c"),
                    "-o",str(exe)],check=True)
    subprocess.run([str(exe)],check=True)

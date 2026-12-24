from pathlib import Path
import re, subprocess as S, tempfile
base=Path(__file__).resolve().parent
src=(base/"dpi_rate_lab_skb.c").read_text()
src=re.sub(r"^#include.*$","",src,flags=re.M)
mock=r"""
#include <assert.h>
#include <errno.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include "dpi_rate_lab.h"
#define SKB_GSO_TCPV4 (1U<<0)
#define SKB_GSO_DODGY (1U<<1)
#define SKB_GSO_TCP_ECN (1U<<2)
#define __SKB_GSO_TCP_FIXEDID (1U<<3)
#define SKB_GSO_TCPV6 (1U<<4)
#define SKB_GSO_UDP_L4 (1U<<17)
#define SKB_GSO_TCP_ACCECN (1U<<19)
#define SKB_GSO_TCP_FIXEDID (1U<<30)
struct tcphdr { unsigned doff; char pad[16]; };
struct udphdr { char pad[8]; };
struct skb_shared_info { u32 gso_type, gso_size, gso_segs; };
struct sk_buff { u32 len; int network_offset, transport_offset; bool encapsulation, transport_set, readable; struct skb_shared_info sh; struct tcphdr tcp; struct udphdr udp; };
static int skb_network_offset(const struct sk_buff *s){return s->network_offset;}
static bool skb_is_gso(const struct sk_buff *s){return s->sh.gso_size!=0;}
static bool skb_transport_header_was_set(const struct sk_buff*s){return s->transport_set;}
static const struct skb_shared_info *skb_shinfo(const struct sk_buff*s){return &s->sh;}
static int skb_transport_offset(const struct sk_buff*s){return s->transport_offset;}
static const void *skb_header_pointer(const struct sk_buff*s,int off,size_t n,void *unused){
 (void)unused;
 if (!s->readable || off<0 || (u64)off+n>s->len) return NULL;
 return n==sizeof(struct tcphdr)?(const void*)&s->tcp:(const void*)&s->udp;
}
"""
test=r"""
int main(void){
 u64 bytes;
 struct sk_buff s={.len=1500,.transport_offset=20,.transport_set=true,.readable=true,.tcp={.doff=5}};
 assert(!dpi_rate_charge_l3(&s,&bytes)&&bytes==1500);
 assert(dpi_rate_charge_l3(NULL,&bytes)==-EINVAL);
 s.network_offset=14;assert(dpi_rate_charge_l3(&s,&bytes)==-EINVAL);s.network_offset=0;
 s.len=6040;s.sh=(struct skb_shared_info){SKB_GSO_TCPV4,1500,4};
 assert(!dpi_rate_charge_l3(&s,&bytes)&&bytes==6160);
 s.encapsulation=true;assert(dpi_rate_charge_l3(&s,&bytes)==-EOPNOTSUPP);s.encapsulation=false;
 s.transport_set=false;assert(dpi_rate_charge_l3(&s,&bytes)==-EOPNOTSUPP);s.transport_set=true;
 s.sh.gso_type|=1U<<18;assert(dpi_rate_charge_l3(&s,&bytes)==-EOPNOTSUPP);s.sh.gso_type=SKB_GSO_TCPV4;
 s.tcp.doff=4;assert(dpi_rate_charge_l3(&s,&bytes)==-EINVAL);s.tcp.doff=5;
 s.readable=false;assert(dpi_rate_charge_l3(&s,&bytes)==-EINVAL);s.readable=true;
 s.transport_offset=-1;assert(dpi_rate_charge_l3(&s,&bytes)==-EINVAL);s.transport_offset=20;
 s.sh.gso_segs=3;assert(dpi_rate_charge_l3(&s,&bytes)==-EINVAL);
 s.sh.gso_type|=SKB_GSO_DODGY;assert(!dpi_rate_charge_l3(&s,&bytes)&&bytes==6160);
 s.len=6060;s.transport_offset=40;s.sh=(struct skb_shared_info){SKB_GSO_TCPV6,1500,4};
 assert(!dpi_rate_charge_l3(&s,&bytes)&&bytes==6240);
 s.len=6028;s.transport_offset=20;s.sh=(struct skb_shared_info){SKB_GSO_UDP_L4,1500,4};
 assert(!dpi_rate_charge_l3(&s,&bytes)&&bytes==6112);
 s.sh.gso_type|=SKB_GSO_TCPV4;assert(dpi_rate_charge_l3(&s,&bytes)==-EOPNOTSUPP);
 s.sh.gso_type=SKB_GSO_UDP_L4;s.readable=false;assert(dpi_rate_charge_l3(&s,&bytes)==-EINVAL);
 puts("16 skb wrapper mock checks PASS (no actual kernel skb execution)");
 return 0;
}
"""
with tempfile.TemporaryDirectory(prefix="dpi-rate-skb-") as tmp:
    f=Path(tmp)/"test_skb.c"; exe=Path(tmp)/"test"
    f.write_text(mock+src+test)
    S.run(["cc","-std=gnu11","-Wall","-Wextra","-Werror","-DDPI_RATE_LAB_USER","-fsanitize=undefined","-pthread","-I",str(base),str(base/"dpi_rate_lab_core.c"),str(f),"-o",str(exe)],check=True)
    S.run([str(exe)],check=True)

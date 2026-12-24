#!/usr/bin/env python3
from telemetry_probe import delta, parse_ct
def dpi(ip="192.168.1.5", target="1.1.1.1", app="video", family=4, ident=4):
 return "\t".join(map(str,[family,6,ip,1234,target,443,4,"sni",app,"name","-",9,100,1,"0x0",7,ident]))
def ct(a,b,ident=4,zone=0,ip="192.168.1.5",target="1.1.1.1",reply_dst="203.0.113.8",family=4):
 return f"ipv{family} 2 tcp 6 100 ESTABLISHED src={ip} dst={target} sport=1234 dport=443 packets=4 bytes={a} src={target} dst={reply_dst} sport=443 dport=7777 packets=3 bytes={b} [HW_OFFLOAD] mark=0 zone={zone} id={ident}"
def check(name,actual,expected):
 assert actual==expected,(name,actual,expected)
 print(name,"PASS")
check("NAT original/reply delta",delta(dpi(),ct(100,200),dpi(),ct(120,240))[:2],({"video":[20,40]},1))
check("changed app",delta(dpi(),ct(100,200),dpi(app="chat"),ct(120,240))[0],{})
check("counter reset",delta(dpi(),ct(100,200),dpi(),ct(1,240))[0],{})
check("conntrack ID changed",delta(dpi(),ct(100,200),dpi(),ct(120,240,ident=5))[0],{})
check("zone ambiguity",delta(dpi(),ct(100,200),dpi(),ct(120,240)+"\n"+ct(150,260,zone=1))[0],{})
check("NAT reply changed",delta(dpi(),ct(100,200),dpi(),ct(120,240,reply_dst="203.0.113.9"))[0],{})
check("ambiguous classification",delta(dpi(),ct(100,200),dpi()+"\n"+dpi(app="chat"),ct(120,240))[0],{})
check("missing accounting",parse_ct(ct(100,200).replace("bytes=100","")),[])
check("missing id",parse_ct(ct(100,200).replace("id=4","")),[])
check("first sample no deltas",delta("","",dpi(),ct(120,240))[0],{})
v6dpi=dpi("2001:db8:0:0:0:0:0:5","2001:db8::6",family=6)
v6ct=lambda a,b:ct(a,b,ip="2001:db8::5",target="2001:db8::6",reply_dst="2001:db8::5",family=6)
check("IPv6 canonical tuple",delta(v6dpi,v6ct(1,2),v6dpi,v6ct(6,10))[:2],({"video":[5,8]},1))
check("no double count",delta(dpi()+"\n"+dpi(),ct(100,200),dpi()+"\n"+dpi(),ct(120,240))[:2],({"video":[20,40]},1))

check("unique nondefault zone never attributed",delta(dpi(),ct(100,200,zone=7),dpi(),ct(120,240,zone=7))[0],{})
check("zone switches never attributed",delta(dpi(),ct(100,200),dpi(),ct(120,240,zone=7))[0],{})

check("missing DPI CT ID rejected",delta(dpi().rsplit("\t",1)[0],ct(100,200),dpi(),ct(120,240))[0],{})
check("DPI CT ID mismatch refused",delta(dpi(ident=9),ct(100,200),dpi(ident=9),ct(120,240))[0],{})
check("DPI CT ID changes between samples",delta(dpi(),ct(100,200),dpi(ident=9),ct(120,240))[0],{})
check("DPI duplicate ids ambiguous",delta(dpi(),ct(100,200),dpi()+"\n"+dpi(ident=9),ct(120,240))[0],{})

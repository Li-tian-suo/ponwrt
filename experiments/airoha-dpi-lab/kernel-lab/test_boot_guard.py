from pathlib import Path
import sys
root=Path(sys.argv[1])
nf=(root/"net/netfilter/nf_flow_table_core.c").read_text()
ppe=(root/"drivers/net/ethernet/airoha/airoha_ppe.c").read_text()
def body(source,start,end):
    i=source.index(start)
    return source[i:source.index(end,i+len(start))]
def before(text,*parts):
    pos=-1
    for part in parts:pos=text.index(part,pos+1)
for source in (nf,ppe):
    assert source.count("static bool dpi_sw_test;")==1
    assert source.count("module_param(dpi_sw_test, bool, 0444);")==1
    assert "module_param(dpi_sw_test, bool, 0644)" not in source
init=body(nf,"int nf_flow_table_init(","EXPORT_SYMBOL_GPL(nf_flow_table_init)")
before(init,"if (dpi_sw_test)","return -EBUSY;","INIT_DELAYED_WORK","rhashtable_init","queue_delayed_work","list_add")
insert=body(ppe,"static void airoha_ppe_foe_insert_entry(","static int airoha_ppe_foe_flow_commit_entry")
before(insert,"if (dpi_sw_test)","return;","spin_lock_bh")
obs=body(ppe,"static void airoha_intra_observe(","static void airoha_intra_flush")
before(obs,"if (dpi_sw_test)","return;","spin_lock_bh","ppe->intra_observed++")
# Forward declaration of intra check is earlier, start at definition.
check=body(ppe,"static bool airoha_intra_check(struct airoha_ppe *ppe, struct sk_buff *skb,\n\t\t\t       u16 hash, bool fin)\n{","static bool airoha_intra_check_reason")
before(check,"if (dpi_sw_test)","return false;","slot->owner","airoha_ppe_foe_write_entry")
replace=body(ppe,"static int airoha_ppe_flow_offload_replace(","static int airoha_ppe_flow_offload_destroy")
before(replace,"if (dpi_sw_test)","return -EBUSY;","rhashtable_lookup_fast","airoha_ppe_foe_flow_commit_entry")
print("Cold-boot guard default/read-only and 5 entry ordering checks: PASS")

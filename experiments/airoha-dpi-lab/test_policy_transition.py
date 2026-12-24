from pathlib import Path
import re
base=Path(__file__).resolve().parent
main=(base/"src/dpi_main.c").read_text()
proc=(base/"src/dpi_proc.c").read_text()
state=(base/"src/dpi_ct_state.c").read_text()
def between(a,b,s):
    i=s.index(a)
    return s[i:s.index(b,i+len(a))]
def ordered(text,*parts):
    i=-1
    for part in parts:
        i=text.index(part,i+1)
begin=between("void dpi_policy_transition_begin(void)","void dpi_policy_transition_end(void)",main)
ordered(begin,"mutex_lock(&dpi_policy_lock)","smp_store_release(&dpi_policy_transition, true)","synchronize_net()")
end=between("void dpi_policy_transition_end(void)","DEFINE_SPINLOCK(dpi_apps_lock)",main)
ordered(end,"smp_store_release(&dpi_policy_transition, false)","mutex_unlock(&dpi_policy_lock)")
commit=between('if (strcmp(cmd, "commit") == 0)',"/* bgrp",proc)
ordered(commit,"dpi_policy_transition_begin()","dpi_commit_app_metadata(new_rs)","rcu_assign_pointer(dpi_active_rs, new_rs)","dpi_rebind_flows_ruleset(old, new_rs)","dpi_policy_transition_end()","call_rcu")
mac=between("void dpi_set_blocked_macs","u32 dpi_tuple_hash",main)
ordered(mac,"dpi_policy_transition_begin()","dpi_ruleset_has_blocks(rcu_dereference(dpi_active_rs))","spin_lock_bh(&dpi_flow_lock)","dpi_ct_state_sweep(cur_epoch, rule_blocks || new_has_macs","spin_unlock_bh(&dpi_flow_lock)","nf_flow_table_cleanup(NULL)","dpi_policy_transition_end()")
hook=between("static unsigned int dpi_classify_forward","static const struct nf_hook_ops",main)
ordered(hook,"dpi_ct_supported_zone(ct)","smp_load_acquire(&dpi_policy_transition)","return NF_DROP;","dpi_ct_state_admit(ct, &mark)")
block=between("if (unlikely(dpi_ct_is_blocked_mark(mark)))","/* Fast per-device MAC",hook)
assert "return NF_DROP;" in block
assert "dpi_ct_mark_update" not in block and "mark_epoch" not in block and "NF_ACCEPT" not in block
rebind=between("void dpi_rebind_flows_ruleset","static struct dpi_blocked_mac_entry",main)
assert "dpi_ct_state_sweep(cur_epoch, new_has_blocks || dpi_blocked_mac_count" in rebind
assert "dpi_ct_is_blocked_mark(cur_mark)" in proc
assert "dpi_ct_blocked_epoch(cur_mark)" not in proc
assert "if (keep_blocked)" in state
print("Policy transition source checks: 10 PASS; no claim of hardware or runtime concurrency validation")

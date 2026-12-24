import unittest
from offload_preflight import (audit_ruleset, mark_conflicts, offline_gate,
                               ROUTED_RULE, BRIDGE_RULE, GATED_RULE)

TEMPLATE = ROUTED_RULE + "\n" + BRIDGE_RULE
EMPTY = {"nftables":[{"metainfo":{"version":"1"}},{"table":{"family":"inet","name":"fw4"}}]}


class OffloadPreflightTests(unittest.TestCase):
    def test_nft_whole_mark(self):
        self.assertEqual(len(mark_conflicts({"pw": 'nft "add rule counter ct mark set mark"'})), 1)

    def test_iptables_whole_mark(self):
        self.assertEqual(len(mark_conflicts({"pw": "iptables -j CONNMARK --save-mark"})), 1)

    def test_masked_mark_not_proven_conflict(self):
        self.assertEqual(mark_conflicts({"pw":"iptables -j CONNMARK --save-mark --mask 0xff"}), [])

    def test_comment(self):
        self.assertFalse(mark_conflicts({"pw":"# ct mark set mark"}))

    def test_no_implicit_ownership(self):
        with self.assertRaises(ValueError):
            offline_gate(TEMPLATE, conflicts=[])

    def test_conflict_despite_claim(self):
        with self.assertRaises(ValueError):
            offline_gate(TEMPLATE, conflicts=[1], ownership_proven=True)

    def test_only_routed(self):
        self.assertEqual(offline_gate(TEMPLATE, conflicts=[], ownership_proven=True),
                         GATED_RULE + "\n" + BRIDGE_RULE)

    def test_changed_template(self):
        with self.assertRaises(ValueError):
            offline_gate(ROUTED_RULE * 2, conflicts=[], ownership_proven=True)

    def test_unknown_ct_not_clear(self):
        self.assertFalse(audit_ruleset(EMPTY)["observed_clear"])

    def test_pending_ct(self):
        self.assertFalse(audit_ruleset(EMPTY, [42])["observed_clear"])

    def test_clear_never_authorizes(self):
        result = audit_ruleset(EMPTY, [])
        self.assertTrue(result["observed_clear"])
        self.assertFalse(result["enable_authorized"])

    def test_bridge_table_is_visible(self):
        rules = {"nftables":[{"flowtable":{"family":"bridge","table":"fw4","name":"fb"}}]}
        self.assertFalse(audit_ruleset(rules, [])["observed_clear"])

    def test_flow_add_is_visible(self):
        rules = {"nftables":[{"rule":{"expr":[{"flow":{"op":"add","flowtable":"ft"}}]}}]}
        self.assertFalse(audit_ruleset(rules, [])["observed_clear"])

    def test_incomplete_json(self):
        for rules in ({}, {"nftables":[]}, {"nftables":[{"rule":{}}]}):
            with self.assertRaises(ValueError):
                audit_ruleset(rules, [])


if __name__ == "__main__":
    unittest.main()

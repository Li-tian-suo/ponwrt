// SPDX-License-Identifier: GPL-2.0-or-later
// Run with ucode -L <upstream checkout>/root/usr/share/ucode regenerate.uc <catalog path> <OAF path>
import * as qos from 'rtl9617c.qos_v2';
import { readfile } from 'fs';
if (length(ARGV) != 2) exit(2);
let cat = qos.load_app_catalog(ARGV[0]);
let compiled = qos.build_dpi_rules_payload(false, [], cat, readfile(ARGV[1]), [], true, {}, [], null);
warn(sprintf('catalog=%d dom=%d sig=%d warnings=%d\n', length(cat.apps), compiled.dom_count, compiled.sig_count, length(compiled.warnings)));
for (let w in compiled.warnings) warn(w+'\n');
if (!length(cat.apps) || !compiled.dom_count || compiled.block_dom_count || compiled.block_sig_count || compiled.block_grp_count) exit(1);
print(compiled.payload);

#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
import json
from pathlib import Path
p = Path(__file__).resolve().parent
catalog = json.loads((p/'files/app_signatures.json').read_text())
assert len(catalog['apps']) == 378
rules = (p/'files/audit.rules').read_text().splitlines()
assert rules[0] == 'begin' and rules[-1] == 'commit'
assert sum(x.startswith('dom ') for x in rules) == 879
assert sum(x.startswith('sig ') for x in rules) == 25
assert not any(x.startswith(('bdom ', 'bsig ', 'bgrp ')) for x in rules)
source = (p/'src/dpi_main.c').read_text()
assert 'rtl_fe_' not in source and 'linux/soc/realtek/' not in source
assert '.enabled = false,' in source and '.audit_enabled = false,' in source
assert 'AUTOLOAD' not in (p/'Makefile').read_text()
assert not any(x.name in ['init.d','hotplug.d','nftables.d'] for x in p.rglob('*'))
print('AN7581 experimental DPI catalog and disabled-by-default guard: PASS')

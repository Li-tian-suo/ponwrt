from pathlib import Path
p=Path(__file__).resolve().parent
s=(p/'src/dpi_proc.c').read_text()
assert s.count('proc_mkdir("airoha_dpi", NULL)')==1
assert s.count('proc_remove(dpi_proc_dir);')==2
assert 'remove_proc_subtree("rtl9617c_dpi"' not in s
assert s.count('proc_remove(dpi_proc_dir);\n\t\tdpi_proc_dir = NULL;')==2
print('proc init error and exit use the exact returned directory pointer: PASS')

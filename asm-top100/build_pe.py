import re, struct, subprocess, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
ASM_NAME = sys.argv[1] if len(sys.argv) > 1 else 'wallpaper.asm'
OUT_NAME = sys.argv[2] if len(sys.argv) > 2 else 'poem-wallpaper.exe'

src = open(os.path.join(HERE, ASM_NAME), encoding='utf-8').read()

dll_funcs = {
    'kernel32.dll': ['ExitProcess','WriteFile','GetEnvironmentVariableW','CreateDirectoryW','CreateFileW','CloseHandle','GetCommandLineW','GetLocalTime','LoadLibraryW','GetProcAddress','FreeLibrary','ReadFile','GetTickCount'],
    'user32.dll': ['SystemParametersInfoW'],
    'gdi32.dll': ['CreateCompatibleDC','CreateDIBSection','SelectObject','DeleteDC','DeleteObject','CreateFontW','SetTextColor','SetBkMode','TextOutW','GdiFlush','CreatePen','Polyline'],
    'advapi32.dll': ['RegSetKeyValueW'],
}

lines = src.split('\n')
body_lines, bss_lines, data_lines = [], [], []
cur = None
for ln in lines:
    s = ln.strip()
    if s.startswith(('BITS ', 'DEFAULT ', 'extern ', 'global ')) or (s.startswith('%define') and 'COMP_SIZE' in s):
        continue
    if s.startswith('section '):
        sec = s.split()[1]
        cur = 'bss' if sec == '.bss' else ('text' if sec == '.text' else 'data')
        continue
    if cur == 'bss': bss_lines.append(ln)
    elif cur == 'data': data_lines.append(ln)
    elif cur == 'text': body_lines.append(ln)

code_text = '\n'.join(body_lines)
new_lines = []
all_imp = [x for fs in dll_funcs.values() for x in fs]
for ln in code_text.split('\n'):
    t = ln.strip()
    if t.startswith('API '):
        fn = t[4:].strip()
        tgt = '[rel iat_' + fn + ']' if fn in all_imp else fn
        new_lines.extend(['sub rsp, 160', 'call ' + tgt, 'add rsp, 160'])
    else:
        new_lines.append(ln)
code_text = '\n'.join(new_lines)
for fn in [f for fs in dll_funcs.values() for f in fs]:
    code_text = re.sub(r'\bcall\s+' + re.escape(fn) + r'\b', 'call [rel iat_' + fn + ']', code_text)

src_defs = [l for l in src.split('\n') if l.strip().startswith('%define') and 'COMP_SIZE' not in l]
lzms_file = os.path.join(HERE, 'poems_lzms.bin')
asm_body = 'BITS 64\nDEFAULT REL\n' + '\n'.join(src_defs) + '\n%define COMP_SIZE ' + str(os.path.getsize(lzms_file)) + '\n'

import_asm = ['align 8']
desc_rows = []
for dll, funcs in dll_funcs.items():
    tag = dll.replace('.', '_')
    for fn in funcs:
        import_asm.append('iat_' + fn + ': dq fnname_' + fn + ' - start_label + 0x1000')
    import_asm.append('align 8')
    import_asm.append('int_' + tag + ': dq ' + ', '.join('fnname_' + fn + ' - start_label + 0x1000' for fn in funcs) + ', 0')
for dll, funcs in dll_funcs.items():
    tag = dll.replace('.', '_')
    desc_rows.append('dd int_' + tag + ' - start_label + 0x1000, 0, 0, dllname_' + tag + ' - start_label + 0x1000, iat_' + funcs[0] + ' - start_label + 0x1000')
import_asm.append('align 8')
import_asm.append('db 0xCA, 0xFE, 0xBA, 0xBE')
import_asm.extend(desc_rows)
import_asm.append('dd 0, 0, 0, 0, 0')
for dll in dll_funcs:
    tag = dll.replace('.', '_')
    import_asm.append("dllname_" + tag + ": db '" + dll + "',0")
for funcs in dll_funcs.values():
    for fn in funcs:
        import_asm.append('align 2')
        import_asm.append('fnname_' + fn + ': dw 0')
        import_asm.append("db '" + fn + "',0")
import_block = '\n'.join(import_asm)

flat_asm = os.path.join(HERE, '_flat_build.asm')
full_asm = (asm_body + 'section .text\nalign 8\nstart_label:\njmp start\n' + code_text + '\n' + '\n'.join(data_lines) + '\n' + import_block + '\nalign 16\nbss_start_marker: db 0xDE, 0xAD, 0xBE, 0xEF\nbss_start_label:\n' + '\n'.join(bss_lines) + '\nbss_end_label:\n')
open(flat_asm, 'w', encoding='utf-8').write(full_asm)

nasm_local = os.path.join(ROOT, 'tools', 'nasm', 'nasm.exe')
nasm = nasm_local if os.path.exists(nasm_local) else 'nasm'
flat_bin = os.path.join(HERE, '_flat_build.bin')
p = subprocess.run([nasm, '-f', 'bin', flat_asm, '-o', flat_bin], capture_output=True, text=True, cwd=HERE)
if p.returncode != 0:
    print('NASM ERROR:', p.stdout, p.stderr)
    raise SystemExit(1)

flat = open(flat_bin, 'rb').read()
os.remove(flat_asm)
os.remove(flat_bin)

imp_marker = bytes([0xCA, 0xFE, 0xBA, 0xBE])
bss_marker = bytes([0xDE, 0xAD, 0xBE, 0xEF])
imp_off = flat.index(imp_marker) + 4
bss_off = flat.index(bss_marker) + 4

raw_init = bytearray(flat[:bss_off-4])
raw_size = (len(raw_init) + 0x1FF) & ~0x1FF
raw_init += b'\x00' * (raw_size - len(raw_init))
HEADER_SIZE = 0x200
imp_size = (len(dll_funcs) + 1) * 20

buf = bytearray(b'\x00' * HEADER_SIZE)
struct.pack_into('<H', buf, 0x00, 0x5A4D)
struct.pack_into('<I', buf, 0x3C, 0x40)
buf[0x40:0x44] = b'PE\x00\x00'
struct.pack_into('<HHIIIHH', buf, 0x44, 0x8664, 1, 0, 0, 0, 240, 0x0022)
opt = 0x58
struct.pack_into('<HBB', buf, opt + 0, 0x20B, 14, 0)
struct.pack_into('<I', buf, opt + 4, raw_size)
struct.pack_into('<I', buf, opt + 16, 0x1000)
struct.pack_into('<I', buf, opt + 20, 0x1000)
struct.pack_into('<Q', buf, opt + 24, 0x140000000)
struct.pack_into('<I', buf, opt + 32, 0x1000)
struct.pack_into('<I', buf, opt + 36, 0x200)
struct.pack_into('<HH', buf, opt + 40, 6, 0)
struct.pack_into('<HH', buf, opt + 48, 6, 0)
struct.pack_into('<I', buf, opt + 56, (0x1000 + len(flat) + 0xFFF) & ~0xFFF)
struct.pack_into('<I', buf, opt + 60, HEADER_SIZE)
struct.pack_into('<HH', buf, opt + 68, 2, 0x0100)
struct.pack_into('<QQ', buf, opt + 72, 0x100000, 0x1000)
struct.pack_into('<QQ', buf, opt + 88, 0x100000, 0x1000)
struct.pack_into('<II', buf, opt + 104, 0, 16)
struct.pack_into('<II', buf, opt + 120, imp_off + 0x1000, imp_size)

s = bytearray(40)
s[0:8] = b'.text\x00\x00\x00'
struct.pack_into('<I', s, 8, len(flat))
struct.pack_into('<I', s, 12, 0x1000)
struct.pack_into('<I', s, 16, raw_size)
struct.pack_into('<I', s, 20, HEADER_SIZE)
struct.pack_into('<I', s, 36, 0xE0000020)
buf[0x148:0x170] = s

out = bytes(buf) + bytes(raw_init)
out_path = os.path.join(HERE, OUT_NAME)
open(out_path, 'wb').write(out)
print('Built ' + out_path + ': ' + str(len(out)) + ' bytes')

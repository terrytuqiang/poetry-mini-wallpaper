"""Pack poems JSON (UTF-16 pool + 16/20-byte index records) and compress via Windows cabinet.dll LZMS."""
import json, struct, ctypes, os
from ctypes import wintypes as wt

HERE = os.path.dirname(os.path.abspath(__file__))
poems = json.load(open(os.path.join(HERE, 'libai_poems100.json'), encoding='utf-8'))
idx = bytearray(); blob = bytearray()
for p in poems:
    def put(s):
        o = len(blob)
        blob.extend(s.encode('utf-16le') + b'\x00\x00')
        return o // 2
    to = put(p['title']); ao = put(p.get('author', '李白'))
    ls = [put(l) for l in p['clauses'][:8]]
    while len(ls) < 8: ls.append(0xFFFF)
    idx.extend(struct.pack('<10H', to, ao, *ls))
raw = bytes(idx) + bytes(blob)
assert len(raw) < 16384
cb = ctypes.windll.LoadLibrary('cabinet.dll')
cb.CreateCompressor.restype = wt.BOOL
cb.CreateCompressor.argtypes = [wt.DWORD, wt.LPVOID, ctypes.POINTER(wt.HANDLE)]
cb.Compress.restype = wt.BOOL
cb.Compress.argtypes = [wt.HANDLE, ctypes.c_char_p, ctypes.c_size_t, ctypes.c_char_p, ctypes.c_size_t, ctypes.POINTER(ctypes.c_size_t)]
h = wt.HANDLE()
assert cb.CreateCompressor(5, None, ctypes.byref(h)), 'CreateCompressor(LZMS) failed'
outbuf = ctypes.create_string_buffer(len(raw) * 2); sz = ctypes.c_size_t(0)
assert cb.Compress(h, raw, len(raw), outbuf, len(outbuf), ctypes.byref(sz))
open(os.path.join(HERE, 'poems_lzms.bin'), 'wb').write(outbuf.raw[:sz.value])
print('Generated poems_lzms.bin:', sz.value, 'bytes (from', len(raw), 'raw bytes)')

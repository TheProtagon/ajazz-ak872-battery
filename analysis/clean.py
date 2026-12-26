"""Copy raw recordings into data/ with the keyboard's own ID bytes and any typed keys replaced.

Usage: python analysis/clean.py RAW_FOLDER ID      (ID = the two unique pairing bytes, for example 12-34)

The ID becomes AA-BB. Key codes in the radio buffer (addresses 71-77) become EE.
The ID is an argument on purpose: writing it here would publish it.
"""
import glob, os, re, sys
from pathlib import Path

raw, ident = Path(sys.argv[1]), sys.argv[2].upper()
assert re.fullmatch(r'[0-9A-F]{2}-[0-9A-F]{2}', ident), 'ID must look like 12-34'
I1, I2 = ident.split('-')
out = Path(__file__).resolve().parent.parent / 'data'
masked = 0

def mask_buffer(b):
    """b = the bytes at 70-77. Keep what the receiver itself writes there, replace everything else."""
    global masked
    b = [{I1: 'AA', I2: 'BB'}.get(x, x) for x in b]
    if b[1:7] == ['02', '02', '1B', 'F3', '5A', 'CC']: return b      # frozen buffer seen after B5 2F, not a key press
    connect = b[4] == 'B5'
    allowed = [{'00', 'F3'} | ({'BB'} if b[1] == 'AA' else set()), {'00', 'FC', 'C2'}, {'00', '50', 'B5'},
               {'00', 'FC'} | ({f'{n:X}9' for n in range(16)} if connect else set()), {'00', '50'} | ({'11'} if connect else set()), {'00', '02'}]
    for i, ok in enumerate(allowed, start=2):
        if b[i] not in ok: b[i] = 'EE'; masked += 1
    return b

def swap(text): return text.replace(ident, 'AA-BB')

for f in sorted(raw.iterdir()):
    n = f.name
    if not re.match(r'(capture|snap|packets|switchon|fast|status-variants|gap-commands)-.*\.(log|csv|txt)$', n): continue
    lines = f.read_text(encoding='utf-8-sig').splitlines()
    if n.startswith('fast-'):
        for i, l in enumerate(lines):
            t, kind, d = l.split(',')
            if kind == 'read': lines[i] = f"{t},{kind},{'-'.join(mask_buffer(d.split('-')))}"
    elif n.startswith('switchon-'):
        for i, l in enumerate(lines):
            t, kind, d = l.split(',')
            if kind == 'unasked': continue
            b = d.split('-'); b[0x70:0x78] = mask_buffer(b[0x70:0x78])
            b[0x78:0x7C] = [{I1: 'AA', I2: 'BB'}.get(x, x) for x in b[0x78:0x7C]]
            lines[i] = f"{t},{kind},{'-'.join(b)}"
    elif n.startswith('snap-'):
        at = {}
        for i, l in enumerate(lines):
            m = re.match(r'(\d+),05,B5-05-(70|74|78)-04-(.*)$', l)
            if m: at[m[1], m[2]] = (i, m[3].split('-'))
        for p in {k[0] for k in at}:
            (i, a), (j, b), (k, c) = at[p, '70'], at[p, '74'], at[p, '78']
            new = mask_buffer(a + b)
            for row, addr, v in ((i, '70', new[:4]), (j, '74', new[4:]), (k, '78', [{I1: 'AA', I2: 'BB'}.get(x, x) for x in c])):
                lines[row] = f"{p},05,B5-05-{addr}-04-{'-'.join(v)}"
    (out / n).write_text('\n'.join(map(swap, lines)) + '\n', encoding='utf-8', newline='\n')
    print('cleaned', n)
print('key code bytes replaced:', masked)

"""Compare the switch-on recordings: old (~2 %) against new (~100 %)."""
import os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data'))
import csv, glob
from collections import Counter
sec = lambda t: int(t[:2])*3600 + int(t[3:5])*60 + float(t[6:])
def load(lab):
    rows = [r for f in sorted(glob.glob(f'switchon-{lab}-*.csv')) for r in csv.reader(open(f, encoding='utf-8-sig'))]
    t0 = sec(rows[0][0])
    return [(sec(t)-t0, d.split('-')) for t, k, d in rows if k == 'dump'], [(sec(t)-t0, d) for t, k, d in rows if k == 'unasked']
A = {l: load(l) for l in ('old', 'new')}
print('A) SWITCH-ON MESSAGES')
for l, (D, U) in A.items():
    print(f'  {l}: {len(D)} reads, {len(U)} reconnect messages'); [print(f'     {t:5.1f}s {d}') for t, d in U]
print('B) RADIO BUFFER 71-77 (reads)')
T = {l: Counter('-'.join(b[0x71:0x78]) for _, b in D) for l, (D, U) in A.items()}
for k in sorted(set(T['old']) | set(T['new']), key=lambda k: -T['old'][k]-T['new'][k]): print(f"  {k}  old {T['old'][k]:5} new {T['new'][k]:5}")
C = {l: [Counter(b[i] for _, b in D) for i in range(256)] for l, (D, U) in A.items()}
ch = [i for i in range(256) if len(set(C['old'][i]) | set(C['new'][i])) > 1]
print(f'C) ADDRESSES: {256-len(ch)} never change with either pair, {len(ch)} do')
print('   distance 0 = same mix of values, 1 = completely different; overall, then only in the 2 s after a reconnect')
def dist(x, y): nx, ny = sum(x.values()), sum(y.values()); return sum(abs(x[k]/nx - y[k]/ny) for k in set(x) | set(y)) / 2
P = {l: [b for t, b in D if any(0 <= t-u <= 2 for u, _ in U)] for l, (D, U) in A.items()}
half = {l: [dist(Counter(b[i] for _, b in D[:len(D)//2]), Counter(b[i] for _, b in D[len(D)//2:])) for i in range(256)] for l, (D, U) in A.items()}
top = lambda c: ' '.join(f'{k}:{100*n//sum(c.values())}%' for k, n in c.most_common(4))
for i in sorted(ch, key=lambda i: -dist(C['old'][i], C['new'][i])):
    o, n = C['old'][i], C['new'][i]; po, pn = Counter(b[i] for b in P['old']), Counter(b[i] for b in P['new'])
    print(f"  {i:02X}  {dist(o,n):.2f} / {dist(po,pn):.2f}  (within one battery {max(half['old'][i], half['new'][i]):.2f})  values {len(o)}/{len(n)}  old {top(o)} | new {top(n)}")

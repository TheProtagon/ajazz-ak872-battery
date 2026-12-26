"""Timeline of one switchon-*.csv: unasked messages, and each run of the same radio-buffer content (70-7A)."""
import sys, csv
from collections import Counter
rows = [r for r in csv.reader(open(sys.argv[1], encoding='utf-8-sig'))]
sec = lambda t: int(t[:2])*3600 + int(t[3:5])*60 + float(t[6:])
t0 = sec(rows[0][0]); runs = []; tally = Counter(); vals = [set() for _ in range(256)]
for t, kind, d in rows:
    if kind == 'unasked': runs.append([sec(t)-t0, sec(t)-t0, 'UNASKED ' + d, 1, set()]); continue
    if kind != 'dump': continue
    b = d.split('-'); key = '-'.join(b[0x71:0x7B]); tally[key] += 1
    for i, x in enumerate(b): vals[i].add(x)
    last = next((r for r in reversed(runs) if not r[2].startswith('UNASKED')), None)
    if last is runs[-1] if runs else False:
        if last[2] == key: last[1] = sec(t)-t0; last[3] += 1; last[4].add(b[0x70]); continue
    runs.append([sec(t)-t0, sec(t)-t0, key, 1, {b[0x70]}])
print('distinct buffer contents 71-7A:'); [print(f'  {n:5} {k}') for k, n in tally.most_common()]
print('unasked:', sum(r[1] == 'unasked' for r in rows), ' addresses that changed:', sum(len(v) > 1 for v in vals))
print('timeline (runs >= 0.4 s, unasked, or rare contents):')
for a, z, k, n, c in runs:
    if k.startswith('UNASKED') or z-a >= .4 or tally[k] <= 6: print(f'  {a:6.2f}-{z:6.2f}s x{n:<4} {k}  ctr {len(c)}')

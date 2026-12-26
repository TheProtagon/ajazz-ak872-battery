"""Summarise fast-*.csv: every kind of radio-buffer message (bytes 71-77), when it appears, and what surrounds each switch-on."""
import sys, csv
from collections import Counter, defaultdict
rows = [(float(t), k, d) for t, k, d in csv.reader(open(sys.argv[1], encoding='utf-8-sig'))]
U = [(t, d) for t, k, d in rows if k == 'unasked']; R = [(t, d[3:], d[:2]) for t, k, d in rows if k == 'read']
print(len(R), 'reads,', len(U), 'unasked'); [print(f'  {t:7.3f}s {d}') for t, d in U]
runs = []
for t, m, c in R:
    if runs and runs[-1][2] == m: runs[-1][1] = t; runs[-1][3] += 1
    else: runs.append([t, t, m, 1])
n = Counter(m for _, m, _ in R); app = defaultdict(list)
for a, z, m, k in runs: app[m].append((a, z-a))
print('message 71-77            reads  times  longest(ms)  seen within 1 s after a switch-on')
for m, k in n.most_common():
    near = sum(any(-.2 <= a-u <= 1 for u, _ in U) for a, _ in app[m])
    print(f'  {m}  {k:6} {len(app[m]):6} {1000*max(l for _, l in app[m]):8.0f}      {near}')

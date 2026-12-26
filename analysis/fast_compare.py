"""Compare fast-old (~2 %) with fast-new (~100 %): radio buffer 70-77 at ~250 reads per second."""
import os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data'))
import csv, glob, re
from collections import Counter
def load(lab):
    rows = [(float(t), k, d) for t, k, d in csv.reader(open(sorted(glob.glob(f'fast-{lab}-*.csv'))[-1], encoding='utf-8-sig'))]
    return [(t, d) for t, k, d in rows if k == 'read'], [(t, d) for t, k, d in rows if k == 'unasked']
def kind(m):
    if m in ('43-00-FC-50-FC-50-02', '1B-F3-FC-50-FC-50-02'): return m + ' receiver background'
    if m == '43-00-00-00-00-00-00': return m + ' background, blanked'
    if re.match(r'(43-00|AA-BB)-C2-B5-.9-11-00$', m): return 'switch-on message (C2-B5-x9-11)'
    if m == '00-00-00-00-00-00-00': return 'all keys released'
    if re.match(r'(02|20)-00-00-00-00-00-00$', m): return 'Shift'
    if re.match(r'[0-9A-F]{2}-([0-9A-F]{2}-){5}[0-9A-F]{2}$', m) and m[:2] in ('00', '02', '20') and m.endswith('-00-00'): return 'other key press'
    return 'UNSORTED ' + m
A = {l: load(l) for l in ('old', 'new')}; K = {}; C = {}
for l, (R, U) in A.items():
    print(f'{l}: {len(R)} reads, {R[-1][0]-R[0][0]:.0f} s, switch-ons {len(U)} at', [round(t, 1) for t, _ in U], [d[-5:-3] for _, d in U])
    K[l] = Counter(kind(d[3:]) for _, d in R); C[l] = Counter(d[:2] for _, d in R)
print('\nKINDS OF MESSAGE  (% of reads)')
for k in sorted(set(K['old']) | set(K['new']), key=lambda k: -K['old'][k]-K['new'][k]):
    print(f"  {k:48} old {K['old'][k]:6} {100*K['old'][k]/sum(K['old'].values()):6.2f}%   new {K['new'][k]:6} {100*K['new'][k]/sum(K['new'].values()):6.2f}%")
print('\nBYTE 70'); no, nn = sum(C['old'].values()), sum(C['new'].values())
for v in sorted(set(C['old']) | set(C['new']), key=lambda v: -C['old'][v]-C['new'][v]): print(f"  {v} old {100*C['old'][v]/no:5.2f}%  new {100*C['new'][v]/nn:5.2f}%", end='')
print('\n\nQUIET TAIL: last 20 s'); 
for l, (R, U) in A.items():
    e = R[-1][0]; print(' ', l, dict(Counter(kind(d[3:]) for t, d in R if t > e-20)))

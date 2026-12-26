"""Look in all-data.csv for anything that follows the battery (old ~2 %, new ~100 % on the iPad)."""
import os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data'))
import csv
from collections import defaultdict, Counter
R = list(csv.DictReader(open('all-data.csv', encoding='utf-8')))
BT = 'keyboard on Bluetooth'
S = {b: defaultdict(list) for b in ('old', 'new', BT)}          # battery -> byte -> one value per pass
dumps = defaultdict(lambda: [None] * 256)
for r in R:
    if not r['source'].startswith('snap-') or r['kind'] != 'answer' or r['battery'] not in S: continue
    b = [int(x, 16) for x in r['data'].split('-')]
    if r['cmd'] in ('02', '05'):
        for i in range(4):
            S[r['battery']][f"{r['cmd']}@{b[2]+i:02X}"].append(b[4+i])
            if r['cmd'] == '05': dumps[r['battery'], r['pass']][b[2]+i] = b[4+i]
    else:
        for i in range(2, 8): S[r['battery']][f"cmd{r['cmd']}[{i}]"].append(b[i])
keys = sorted(S['old']); print('1) BYTES:', len(keys), 'tracked, 3 passes per state')
h = lambda v: ' '.join(f'{x:02X}' for x in v)
const = [k for k in keys if len(set(S['old'][k] + S['new'][k] + S[BT][k])) == 1]
print('   never change in any state:', len(const))
print('   same set of values with old and new:', sum(set(S['old'][k]) == set(S['new'][k]) for k in keys))
print('   old and new never overlap (every candidate):')
for k in keys:
    o, n = S['old'][k], S['new'][k]
    if not set(o) & set(n):
        print(f"     {k:9} old {h(o)} | new {h(n)} | BT {h(S[BT][k])}   {'steady in both' if len(set(o)) == len(set(n)) == 1 else 'jumps around'}")
print('   single bits steady in each state but different:')
for k in keys:
    for bit in range(8):
        o = {x >> bit & 1 for x in S['old'][k]}; n = {x >> bit & 1 for x in S['new'][k]}
        if len(o) == len(n) == 1 and o != n: print(f'     {k} bit {bit}: old {o.pop()} new {n.pop()}, BT {[x >> bit & 1 for x in S[BT][k]]}')
print('2) VOLTAGE-LIKE 16-bit values (1800-3400 mV) that are always higher with the new pair and within 150 of each other per state:')
hits = 0
for a in range(255):
    for name, f in (('LE', lambda d: d[a] | d[a+1] << 8), ('BE', lambda d: d[a] << 8 | d[a+1])):
        o = [f(dumps['old', p]) for p in '123']; n = [f(dumps['new', p]) for p in '123']
        if all(1800 <= x <= 3400 for x in o + n) and min(n) > max(o) and max(o)-min(o) < 150 and max(n)-min(n) < 150:
            hits += 1; print(f'     05@{a:02X} {name} old {o} new {n}')
print('     hits:', hits)
print('3) RADIO BUFFER, share of reads (30 s runs)')
T = {b: Counter() for b in ('old', 'new')}
for r in R:
    if r['kind'].startswith('radio') and '1B' not in r['source']: T[r['battery']][r['data']] += int(r['count'])
for k in sorted(set(T['old']) | set(T['new'])):
    print(f"     {k}  old {100*T['old'][k]/sum(T['old'].values()):4.1f}%  new {100*T['new'][k]/sum(T['new'].values()):4.1f}%")
print('4) CYCLING BYTE in unasked messages')
for b in ('old', 'new'):
    seq = [int(r['data'].split('-')[6], 16) for r in R if r['kind'] == 'unasked' and r['source'].startswith('capture') and r['battery'] == b]
    steps = [((y >> 4) - (x >> 4)) % 16 for x, y in zip(seq, seq[1:])]
    print(f"     {b}: {h(seq)}\n        low digits {Counter(x & 15 for x in seq)}  steps {Counter(steps)}")
print('5) WHERE THE KNOWN ANSWERS COME FROM')
d = dumps['new', '1']
print('     05@80-8F:', h(d[0x80:0x90]), '=', d[0x80:0x90]); print('     sorted  :', sorted(d[0x80:0x90]))
print('     05@98-9D:', h(d[0x98:0x9E]), ' (unasked message = 69 then AA BB C2 B5 x9 11)')
for v, what in ((0x38, '56'), (0x64, '100'), (0x02, '2')):
    print(f'     {what}: ' + ' | '.join(f"{b} {[f'{i:02X}' for i in range(256) if all(dumps[b, p][i] == v for p in '123')]}" for b in ('old', 'new')))

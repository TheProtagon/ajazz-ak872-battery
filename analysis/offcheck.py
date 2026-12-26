"""Check whether the receiver's background message continues while the keyboard is off. Usage: offcheck.py data/switchon-old-083311.csv"""
import sys, csv
rows = [r for r in csv.reader(open(sys.argv[1], encoding='utf-8-sig'))]
sec = lambda t: int(t[:2])*3600 + int(t[3:5])*60 + float(t[6:])
t0 = sec(rows[0][0]); D = [(sec(t)-t0, d.split('-')) for t, k, d in rows if k == 'dump']; U = [sec(t)-t0 for t, k, d in rows if k == 'unasked']
BG = '00-FC-50-FC-50-02'
def show(name, W):
    bg = sum('-'.join(b[0x72:0x78]) == BG for _, b in W); print(f"{name}: {len(W)} reads, background message in {100*bg/len(W):.0f}%, distinct values at 70: {len({b[0x70] for _, b in W})}")
for u in U: show(f'  3 s before reconnect at {u:5.1f}s', [x for x in D if u-3 <= x[0] < u-.1])
show('whole recording', D)
near = lambda t: any(0 <= t-u <= 1.5 for u in U)
print('addresses whose value in the 1.5 s after a reconnect was never seen otherwise:')
for i in range(256):
    a = {b[i] for t, b in D if near(t)}; o = {b[i] for t, b in D if not near(t)}
    if a - o: print(f'  {i:02X}: only after reconnect {sorted(a-o)[:12]}  otherwise {len(o)} values {sorted(o)[:6]}')

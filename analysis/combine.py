"""Merge every recording in this folder into all-data.csv, labelled with the battery that was in."""
import os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data'))
import csv, glob, re
BATTERY = {  # from what the user confirmed during the session
    'capture-20261226-075904.log': 'old', 'capture-20261226-075916.log': 'old', 'capture-20261226-080433.log': 'new'}
rows = []
def add(time, source, battery, kind, pas, cmd, data, count=1, note=''):
    rows.append(dict(time=time, source=source, battery=battery, kind=kind, **{'pass': pas}, cmd=cmd, data=data, count=count, note=note))
for f in sorted(glob.glob('capture-*.log')):
    for line in open(f, encoding='utf-8-sig'):
        m = re.match(r'(\S+)\s+(vendor-B5|media|system|extra-04)\s+([0-9A-F]{2}(?:-[0-9A-F]{2})+)\s*$', line)
        if m: add(m[1], f, BATTERY[f], 'unasked' if m[2] == 'vendor-B5' else m[2], '', '', m[3])
# query.ps1 printed to the screen only, so its answers are copied from the session output
for bat, ts, d in (('old', '08:11:13.815 08:11:14.522 08:11:15.230 08:11:15.944 08:11:16.949 08:11:17.953', 'C9'),
                   ('new', '08:12:58.223 08:12:58.936 08:12:59.642 08:13:00.348 08:13:01.350', '39'), ('new', '08:13:02.376', '69')):
    for t in ts.split(): add(t, 'query.ps1 (screen output)', bat, 'answer', '', '01', f'B5-01-01-38-C2-B5-{d}-11')
add('08:13:01.841', 'query.ps1 (screen output)', 'new', 'unasked', '', '', 'B5-69-AA-BB-C2-B5-69-11')
for f in sorted(glob.glob('snap-*.csv')):
    bat = 'old' if '-old' in f else 'new' if '-new' in f else 'keyboard on Bluetooth' if '-test-' in f else 'not recorded (2F incident)'
    t = re.search(r'(\d\d)(\d\d)(\d\d)\.csv', f)
    for line in open(f, encoding='ascii'):
        p, c, d = line.strip().split(',')
        add(':'.join(t.groups()), f, bat, 'answer' if d.split('-')[1:2] == [c] else 'unasked', p, c, d)
for f in sorted(glob.glob('packets-*.txt')):
    t = re.search(r'(\d\d)(\d\d)(\d\d)\.txt', f)
    for line in open(f, encoding='ascii'):
        m = re.match(r'(\S+)\s+seen (\d+)x, different counters: (\d+)', line)
        if m: add(':'.join(t.groups()), f, 'old' if '-old' in f else 'new', 'radio buffer 71-77', '', '05', m[1], m[2], f'{m[3]} counters; key codes masked KK')
rows.sort(key=lambda r: r['time'])
with open('all-data.csv', 'w', newline='', encoding='utf-8') as fh:
    w = csv.DictWriter(fh, rows[0].keys()); w.writeheader(); w.writerows(rows)
from collections import Counter
print(len(rows), 'rows'); [print(f'  {n:5} {k}') for k, n in sorted(Counter((r['battery'], r['kind']) for r in rows).items())]

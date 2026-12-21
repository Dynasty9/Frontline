"""Temporary: what every thread of the game was doing in the kernel during its slow frames."""
import collections, os, re, subprocess, sys, time
out_path, log = sys.argv[1], sys.argv[2]
def find():
    for d in os.listdir('/proc'):
        if d.isdigit():
            try: a = open(f'/proc/{d}/cmdline').read().split('\0')
            except OSError: continue
            if 'odot' in os.path.basename(a[0]) and '--path' in a and any('hitch-log' in x for x in a): return d
pid = None
while pid is None:
    pid = find(); time.sleep(0.2)
holders = collections.Counter(); next_scan = 0
ring = collections.deque(maxlen=600000)
names = {}
def rd(p):
    try:
        fd = os.open(p, os.O_RDONLY)
        try: return os.read(fd, 1500).decode(errors='replace')
        finally: os.close(fd)
    except OSError: return ''
tids, next_ls = [], 0
while os.path.exists(f'/proc/{pid}'):
    now = time.time()
    if now > next_ls:
        try: tids = os.listdir(f'/proc/{pid}/task')
        except OSError: break
        next_ls = now + 0.02
    row = []
    for t in tids:
        st = rd(f'/proc/{pid}/task/{t}/stat')
        if not st: continue
        state = st[st.rfind(')') + 2]
        names.setdefault(t, st[st.find('(') + 1:st.rfind(')')])
        if state == 'R': row.append((t, 'RUNNING')); continue
        k = rd(f'/proc/{pid}/task/{t}/stack')
        fr = [re.sub(r'\[<.*?>\] |\+0x.*', '', x) for x in k.split('\n')[:7]]
        row.append((t, state + ' ' + '<'.join(sys.intern(x) for x in fr if x)))
    ring.append((now, row))
    main = next((w for t, w in row if t == pid), '')
    if main.startswith('D') and now > next_scan:
        next_scan = now + 0.01
        for d in os.listdir('/proc'):
            if d.isdigit() and d != pid:
                for t in (os.listdir(f'/proc/{d}/task') if os.path.exists(f'/proc/{d}/task') else []):
                    k = rd(f'/proc/{d}/task/{t}/stack')
                    if re.search('smap|show_map|m_start|m_next|task_mmu|pagemap|khugepaged_scan|walk_page|access_remote|mmget', k):
                        who = rd(f'/proc/{d}/comm').strip()
                        holders[(who, '<'.join(re.sub(r'\[<.*?>\] |\+0x.*', '', x) for x in k.split('\n')[:9]))] += 1
    time.sleep(0.0015)
text = ''
for _ in range(100):
    text = rd(log) and open(log, errors='replace').read()
    if text: break
    time.sleep(0.1)
rows = list(ring)
with open(out_path, 'w') as f:
    gaps = sorted(b[0] - a[0] for a, b in zip(rows, rows[1:]))
    print(f'SAMPLES {len(rows)} median gap {gaps[len(gaps)//2]*1000:.1f} ms', file=f)
    for (who, k), n in holders.most_common(12): print(f'OUTSIDE {n} {who}: {k}', file=f)
    for m in re.finditer(r'STALL ([\d.]+) ([\d.]+) (.*)', text):
        a, b = float(m[1]), float(m[2])
        c = collections.Counter(); n = 0
        for t, row in rows:
            if a <= t <= b:
                n += 1
                for tid, what in row: c[(names[tid] + (' MAIN' if tid == pid else ' ' + tid), what)] += 1
        print(f'STALLED {(b-a)*1000:.1f} ms, {n} samples: {m[3]}', file=f)
        for (who, what), k in c.most_common(16): print(f'    {k:3d} {who}: {what}', file=f)

"""Windows opens res://Scripts/Car.gd when the file is called scripts/car.gd. Linux doesn't. This finds every such name before Linux does.
Looks at each res:// path written anywhere (paths with %s in them are matched against what is there) and at uid caches. Prints nothing when all is well."""
import os, re, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
SKIP = {'.git', '.engine', '.cache', '.godot', 'build', 'shots', 'node_modules'}
have, low = set(), {}
for d, ds, fs in os.walk('.'):
    ds[:] = [x for x in ds if x not in SKIP]
    for n in fs + ds:
        p = os.path.join(d, n).replace('\\', '/')[2:]; have.add(p); low.setdefault(p.lower(), []).append(p)
bad = [f'two names that only differ in capitals: {v}' for v in low.values() if len(v) > 1]
n = 0
for p in sorted(have):
    if not p.endswith(('.gd', '.tscn', '.tres', '.gdshader', '.gdshaderinc', '.json', '.cfg', '.godot', '.import')) or p.startswith('tools/'): continue
    for q in re.findall(r'res://([^"\'\s\]\)]+)', open(p, encoding='utf8', errors='ignore').read()):
        q = q.rstrip('/').split('::')[0]; n += 1
        if not q or q.startswith(('.godot', '.cache', 'shots', 'build')) or q in have: continue
        if '%' in q:
            r = re.compile('^' + re.sub(r'%0?\d*[sd]', '.+', re.escape(q).replace(r'\%', '%')) + '$')
            if any(r.match(h) for h in have): continue
            if any(re.match(r.pattern, h, re.I) for h in have): bad.append(f'{p}: {q}')
        elif q.lower() in low: bad.append(f'{p}: {q}  is called  {low[q.lower()][0]}')
        elif '--all' in sys.argv: bad.append(f'{p}: {q}  not there')
print('\n'.join(bad) if bad else f'{n} paths, all spelled as the files are'); sys.exit(1 if bad else 0)

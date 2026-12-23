"""Trunk lids, hatches, rear doors and rear side doors for build-cars.py. The body stays one mesh; the pieces that can open are cut out of it
along clean lines and marked in the vertex colour, so the game can lift them out of the mesh when somebody opens one."""
import numpy as np
GAP = .004
BARN = ('van', 'step', 'armored'); GATE = ('hearse', 'conversion', 'boxer', 'bus')  # two doors / one door hinged at the side


def strip(m, mat, A, B, both=True, N=None):
    """A band between two lines of points, seen from both sides."""
    G = np.stack([np.asarray(A, float), np.asarray(B, float)], 0)
    m.grid(mat, G, None, None, False)
    if both: m.grid(mat, G, None, None, True)


def facing(m, mat, G, to):
    """A smooth sheet that shows its face to the point `to`."""
    G = np.asarray(G, float); n = np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1)); m.grid(mat, G, None, None, bool(((np.asarray(to) - G) * n).sum() < 0))


def loop_lerp(P, Q, n): return np.linspace(0, 1, n)[:, None] * (np.asarray(Q, float) - P) + P


def plan(m, name, c, k):
    """Adds what is seen inside an opening and returns the parts to cut out. Everything here is in the shape before it is bent."""
    L, hw, R, z0, (s1, s2, s3, s4), yb, yr, wb, wr, Ra, uf, bt, iw, fl = (k[q] for q in ('L', 'hw', 'R', 'z0', 's', 'yb', 'yr', 'wb', 'wr', 'Ra', 'uf', 'bt', 'iw', 'fl'))
    H = yr - .035 - yb; cargo = c.get('cargo'); solid = c.get('panel', False); lidded = k['lid']; ex = c.get('ex', ()); parts = []; hold = None
    sidew = lambda y: wb + (wr - wb) * np.clip((y - yb) / H, 0, 1)**1.12
    never = {'under', 'carpet', 'seat', 'grate'}
    rows = k['rows']
    if lidded:
        X = hw * (.86 if 'lip' in ex else .80); zf = s4 - z0 + .03; cut = c['tail'] - .080
        parts.append(dict(name='trunk', kind='trunk', skip=never | {'liner', 'dash', 'plate', 'door'}, own=True, axis='x', angle=-1.15, pivot=[0, c['deck'] + .02, zf], fields=[lambda P, Q: np.abs(P[:, 0]) - X, lambda P, Q, zf=zf: zf - P[:, 2], lambda P, Q: cut - P[:, 1]]))  # zf is bound here: further down it means the front of a door
        Xf = min(X, hw - .41); zr = L - z0 - .035; floor = c['rock'] + .13; ns, nx = 14, 10
        def ring(x, y, za, zb):  # round the opening: front, right, back, left
            z = np.linspace(za, zb, ns); xs = np.linspace(-x, x, nx); Y = lambda zz: k['top'](np.clip(zz + z0, 0, L)) + y[0] if isinstance(y, tuple) else np.full(np.shape(zz), y)
            f = lambda xx, zz: np.stack([xx, Y(zz), zz], -1)
            return [f(xs, np.full(nx, za)), f(np.full(ns, x), z), f(xs[::-1], np.full(nx, zb)), f(np.full(ns, -x), z[::-1])]
        mid = min(c['tail'], c['deck']); rr = [ring(X, (-.010,), zf, zr), ring(X - .015, (-.055,), zf, zr - .02), ring(X - .015, mid - .13, zf, zr - .03), ring(Xf, mid - .20, zf, zr - .05), ring(Xf, floor, zf, zr - .11)]
        for a, b, mat in ((0, 1, 'trim'), (1, 2, 'carpet'), (2, 3, 'carpet'), (3, 4, 'carpet')):
            for A, B in zip(rr[a], rr[b]): facing(m, mat, np.stack([A, B]), (0, mid + .3, (zf + zr) / 2))
        gx, gz = np.meshgrid(np.linspace(-Xf, Xf, 8), np.linspace(zf, zr - .11, 8), indexing='ij'); facing(m, 'carpet', np.stack([gx, np.full(gx.shape, floor), gz], -1), (0, 5, 0)); hold = [Xf, floor, zf, zr - .11]
    elif not c.get('truck') and not c.get('bed') and name != 'citybus':
        tall = solid or c.get('tails') == 'tall'; low = uf - .100 if tall else uf * .92; cut = bt + .014 if tall else c['tail'] - .080; ya = min(c['tail'] - .085, bt + .022 + .46) + .012 if tall else c['tail'] - .02; up = .90 if solid else .950; tp = .94 if solid else .955
        def lim(y): q = np.clip((y - ya) / max(yb + .05 - ya, .02), 0, 1); q = q * q * (3 - 2 * q); return low * (1 - q) + sidew(y) * up * q
        zl = lambda y: s4 + (s3 - s4) * np.clip((y - yb) / H, 0, 1) - z0; roof = lambda x, y: yb + tp * H + .034 * (1 - (x / wr)**2)
        F = [lambda P, Q: np.abs(P[:, 0]) - lim(P[:, 1]), lambda P, Q: zl(P[:, 1]) - .075 - P[:, 2], lambda P, Q: P[:, 1] - roof(P[:, 0], P[:, 1]), lambda P, Q: cut - P[:, 1]]; skip = never | {'dash', 'lamp_tail', 'door'}
        if name in BARN:
            for s, nm in ((1, 'back_r'), (-1, 'back_l')): parts.append(dict(name=nm, kind='gate', skip=skip, own=s > 0, axis='y', angle=1.95 * s, pivot=[s * (low + .01), 0, L - z0 - .02], fields=F + [lambda P, Q, s=s: -s * P[:, 0]]))
        elif name in GATE: parts.append(dict(name='back', kind='gate', skip=skip, own=True, axis='y', angle=1.75, pivot=[low + .01, 0, L - z0 - .02], fields=F))
        else: parts.append(dict(name='hatch', kind='hatch', skip=skip, own=True, axis='x', angle=-float(np.arctan2(H, s4 - s3) + .12), pivot=[0, yr - .02, s3 - z0 + .04], fields=F))
        # the frame round the opening
        yu = np.linspace(yb + tp * H, yb + .001, 14); S = [np.stack([lim(yu), yu, zl(yu)], -1)]
        yy = np.array([float(k['top'](np.array(q))) for q in np.linspace(s4 + .01, L - .02, 6)]); S.append(np.stack([lim(yy), yy, np.linspace(s4 + .01, L - .02, 6) - z0], -1)); yd = np.linspace(min(yy[-1], c['tail'] - .03), cut, 8); S.append(np.stack([lim(yd), yd, np.full(8, L - z0 - .004)], -1))
        P = np.concatenate(S); o = np.array([0, -.035, -.05]); lp = np.concatenate([P, (P * [-1, 1, 1])[::-1], P[:1]])
        n_ = len(P); xb = np.linspace(P[-1, 0], -P[-1, 0], 8)[1:-1]; xt = np.linspace(-P[0, 0], P[0, 0], 8)[1:-1]; bot = np.stack([xb, np.full(6, cut), np.full(6, L - z0 - .004)], -1); topl = np.stack([xt, roof(xt, 0), np.full(6, zl(yb + tp * H))], -1)
        lp = np.concatenate([P, bot, (P * [-1, 1, 1])[::-1], topl, P[:1]]); strip(m, 'trim', lp + [0, -.004, -.002], lp * [.985, 1, 1] + o)
        # lining between the cabin and the tail
        xw, ze, za = hw - .13, L - z0 - .075, s4 - .06 - z0; ym = lambda q: float(k['top'](np.array(min(q + z0, L - .05)))) - .04
        for sx in (1, -1): facing(m, 'door', np.stack([[[sx * xw, fl, z], [sx * xw, ym(z) - .02, z]] for z in np.linspace(za, ze, 6)]), (0, .8, 0))
        facing(m, 'door', np.stack([[[x, fl, ze], [x, cut - .01, ze + .012]] for x in np.linspace(-xw, xw, 8)]), (0, .8, 0)); zc = min(s4 + .2, L - .22) - z0 - .03
        facing(m, 'carpet', np.stack([[[x, fl + .001, zc], [x, fl + .001, ze]] for x in np.linspace(-xw, xw, 6)]), (0, 5, 0))
        zi = (min(rows[-1][0] + .36, ze - .50) if rows else 0.) if not solid else k['sz'] + .62 - z0; hold = [min(iw - .05, hw - .16), fl, zi, ze]
    elif cargo in ('box', 'ambulance'):
        a0, a1, w, y0, y1 = k['load']; e = .07 if cargo == 'box' else .10; F = [lambda P, Q: P[:, 0] - (w - e), lambda P, Q: -P[:, 0] - (w - e), lambda P, Q: a1 - z0 - .05 - P[:, 2], lambda P, Q: y0 + .06 - P[:, 1], lambda P, Q: P[:, 1] - (y1 - .11 - (.02 if cargo != 'box' else 0))]
        if cargo == 'box': parts.append(dict(name='back', kind='roll', skip={'under', 'lamp_tail'}, own=False, axis='roll', angle=.94, pivot=[0, y1 - .11, a1 - z0 - .02], fields=F))
        else:
            for s, nm in ((1, 'back_r'), (-1, 'back_l')): parts.append(dict(name=nm, kind='gate', skip={'under', 'lamp_tail', 'beacon'}, own=False, axis='y', angle=1.95 * s, pivot=[s * (w - e), 0, a1 - z0], fields=F + [lambda P, Q, s=s: -s * P[:, 0]]))
        x, za, zb, ya, yc = w - .04, a0 + .05 - z0, a1 - .03 - z0, y0 + .055, y1 - .06; mid = (0, (ya + yc) / 2, (za + zb) / 2); u = np.linspace(-1, 1, 7); v = np.linspace(0, 1, 12)
        for sx in (1, -1): facing(m, 'liner', np.stack([[[sx * x, q, za + (zb - za) * t] for t in v] for q in (ya, (ya + yc) / 2, yc)]), mid)
        facing(m, 'grate', np.stack([[[a * x, ya, za + (zb - za) * t] for t in v] for a in u]), mid); facing(m, 'liner', np.stack([[[a * x, yc, za + (zb - za) * t] for t in v] for a in u]), mid); facing(m, 'liner', np.stack([[[a * x, q, za] for q in (ya, yc)] for a in u]), mid)
        q = [(-x, ya), (x, ya), (x, yc), (-x, yc), (-x, ya)]; r = [(-(w - e), y0 + .06), (w - e, y0 + .06), (w - e, y1 - .11), (-(w - e), y1 - .11), (-(w - e), y0 + .06)]
        strip(m, 'trim', [[a, b, zb] for a, b in q], [[a, b, zb + .025] for a, b in r]); hold = [x - .05, ya, za, zb]
    elif cargo == 'garbage': a0, a1, w, y0, y1 = k['load']; hold = [w - .12, y0 - .08, a1 - .96 - z0, a1 - .06 - z0]  # the open hopper
    drs = c['doors']; bench = None
    inner = lambda y: np.where(y < yb, iw - .015, sidew(y) - .055); yt = yb + .955 * H; ar = Ra + .07; ay = R + .015
    def skin(z, y):
        s = np.array(z + z0); r0 = c['rock']; t = np.clip((y - r0) / (k['top'](s) - .055 - r0), 0, 1); low_ = k['width'](s) - .03 + .032 * np.sin(np.pi * t)**.8 - .05 * (1 - np.clip(t / .16, 0, 1)) - .012 * t; return np.where(y < yb - .02, low_, sidew(y))
    def door(nm, sx, front, back, ybot, hinge):
        parts.append(dict(name=nm, kind='door', skip=never, own=False, axis='y', angle=1.15 * sx, pivot=[sx * (hw - .01), 0, hinge + .004], fields=[lambda P, Q: inner(P[:, 1]) - sx * P[:, 0], lambda P, Q: np.where(np.abs(P[:, 0]) > hw + .005, hinge, front(P[:, 1])) - P[:, 2], lambda P, Q: P[:, 2] - back(P[:, 1]), lambda P, Q: ybot - Q[:, 1], lambda P, Q: P[:, 1] - yt]))
        yy = np.concatenate([np.linspace(ybot, yb - .021, 14), np.linspace(yb, yt, 9)]); fr = np.stack([yy, front(yy)], -1); dn = np.stack([yy, back(yy)], -1)[::-1]; tp_ = loop_lerp(fr[-1], dn[0], 8)[1:-1]; bo = loop_lerp(dn[-1], fr[0], 8)[1:]; W = np.concatenate([fr, tp_, dn, bo])
        for shrink, tag in ((0., 0), (.012, nm)):
            V = W.copy(); m_ = np.array([yb]); cy, cz = (ybot + yt) / 2, (front(m_)[0] + back(m_)[0]) / 2; V[:, 0] -= np.sign(V[:, 0] - cy) * shrink; V[:, 1] -= np.sign(V[:, 1] - cz) * shrink; xo = np.array([float(skin(z, y)) for y, z in V]) - .012; xi = np.minimum(inner(V[:, 0]) + .004, xo - .01)
            strip(m, 'trim' if not tag else 'trim~' + nm, np.stack([sx * xo, V[:, 0], V[:, 1]], -1), np.stack([sx * xi, V[:, 0], V[:, 1]], -1))
    if len(drs) >= 3:
        zf, zr = drs[-2] - z0, drs[-1] - z0; az = c['ax'][1] - z0
        def back(y, zr=zr, az=az):
            q = np.where(y > yb, np.minimum(zr, s4 + (s3 - s4) * np.clip((y - yb) / H, 0, 1) - z0 - .075), zr); d = ar**2 - (y - ay)**2
            return np.minimum(q, np.where(d > 0, az - np.sqrt(np.maximum(d, 0)), 99.))
        for sx, nm in ((1, 'door_r'), (-1, 'door_l')): door(nm, sx, lambda y, z=zf: np.full(np.shape(y), z), back, c['rock'] + .075, zf)
    if name not in ('citybus', 'bus', 'garbage', 'step'):  # the front passenger's door; its edge follows the windshield pillar and clears the wheel
        zf, zr = drs[0] - z0, drs[1] - z0 - (.012 if len(drs) >= 3 else 0.); az = c['ax'][0] - z0; f0 = zf
        def front(y, az=az, f0=f0):
            y = np.asarray(y, float); q = np.where(y > yb, np.maximum(f0, s1 + (s2 - s1) * np.clip((y - yb) / H, 0, 1) - z0 + .075), f0); d = ar**2 - (y - ay)**2
            return np.maximum(q, np.where(d > 0, az + np.sqrt(np.maximum(d, 0)), -99.))
        door('door_f', 1, front, lambda y, z=zr: np.full(np.shape(y), z), c['rock'] + .075, f0)
    if len(rows) > 1 and name not in ('citybus', 'bus', 'step', 'armored', 'hearse'): bench = [k['sy'] + .085, rows[-1][0], iw * .92]
    for i, p in enumerate(parts): p['tag'] = i + 1
    return parts, hold, bench


def tail_z(m, x, y):
    """How far back the finished body reaches at a point seen from behind."""
    best = -9.
    for mat, d in m.p.items():
        if mat.split('~')[0] not in ('paint', 'trim', 'chrome', 'cargo', 'vinyl', 'canvas', 'steel'): continue
        P = np.concatenate(d[0]); T = P[np.concatenate(d[3]).reshape(-1, 3)]; T = T[(T[:, :, 0].min(1) <= x) & (T[:, :, 0].max(1) >= x) & (T[:, :, 1].min(1) <= y) & (T[:, :, 1].max(1) >= y)]
        if not len(T): continue
        a = T[:, 0, :2]; v0, v1, v2 = T[:, 1, :2] - a, T[:, 2, :2] - a, np.array([x, y]) - a; q = v0[:, 0] * v1[:, 1] - v1[:, 0] * v0[:, 1]; ok = np.abs(q) > 1e-10; q = np.where(ok, q, 1)
        u = (v2[:, 0] * v1[:, 1] - v1[:, 0] * v2[:, 1]) / q; w = (v0[:, 0] * v2[:, 1] - v2[:, 0] * v0[:, 1]) / q; hit = ok & (u >= -1e-6) & (w >= -1e-6) & (u + w <= 1 + 1e-6)
        if hit.any(): best = max(best, float((T[:, 0, 2] + u * (T[:, 1, 2] - T[:, 0, 2]) + w * (T[:, 2, 2] - T[:, 0, 2]))[hit].max()))
    return best


def grips(m, c, parts, k):
    """Handles on whatever closes the back, and a list of all handles with the part each one opens. The side doors have theirs already."""
    L, z0, yb = k['L'], k['z0'], k['yb']; out = []; names = {p['name'] for p in parts}
    for sx in (1, -1):
        for i, d in enumerate(c['doors'][1:3]):
            who = ('door_f' if sx > 0 else 'driver') if i == 0 else ('door_r' if sx > 0 else 'door_l')
            if who == 'driver' or who in names: out.append(dict(part=who, at=[sx * (float(k['width'](np.array(d))) - .012), yb - .13, d - .16 - z0]))
    for p in parts:
        if p['kind'] == 'door': continue
        box = k['load']; x = 0.
        if p['kind'] == 'trunk': y = c['tail'] - .050
        elif p['kind'] == 'roll': y = box[3] + .20
        elif p['kind'] == 'hatch': y = min(c['tail'] - .035, yb - .045)
        else: y = box[3] + .75 if box else yb - .16; x = {'back_r': .075, 'back_l': -.075}.get(p['name'], -(abs(p['pivot'][0]) - .13))
        z = tail_z(m, x, y); z = z if z > 0 else L - z0; tall = p['kind'] == 'gate'; s = (.026, .15, .030) if tall else (.15, .026, .030)
        m.rbox('trim~' + p['name'], (x, y, z + .004), (s[0] + .022, s[1] + .022, .016), .006); m.rbox(('chrome' if c['trim'] != 'black' else 'trim') + '~' + p['name'], (x, y, z + .022), s, .010); out.append(dict(part=p['name'], at=[x, y, z + .020]))
    return out


def gather(m, parts):
    """Puts geometry that was made for a part (material~part, or ~lid for whatever closes the back) in with the rest, and remembers whose it is."""
    own = {}; lid = next((p['tag'] for p in parts if p['own']), 0); names = {p['name']: p['tag'] for p in parts}
    for mat in [q for q in m.p if '~' in q]:
        base, who = mat.split('~'); P, N, U, I, _ = m.p.pop(mat); start = m.p[base][4] if base in m.p else 0; P = np.concatenate(P); m.add(base, P, np.concatenate(N), np.concatenate(U), np.concatenate(I)); own.setdefault(base, []).append((start, start + len(P), lid if who == 'lid' else names.get(who, 0)))
    return own


def clip(poly, g, at):
    """Cuts a polygon (rows of attributes, with the field values behind them) at field g = at. Returns the part below and the part above."""
    lo, hi = [], []; n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]; da, db = a[g] - at, b[g] - at
        if da <= 0: lo.append(a)
        if da >= 0: hi.append(a)
        if da * db < 0: q = a + (b - a) * (da / (da - db)); lo.append(q); hi.append(q)
    return (lo if len(lo) > 2 else None), (hi if len(hi) > 2 else None)


def split(m, P0, parts, own):
    """Cuts the parts out of the finished body. Fills m.tags with the part each vertex belongs to."""
    m.tags = {}
    for mat, d in m.p.items():
        P, N, U, I = (np.concatenate(q) for q in d[:4]); T = I.reshape(-1, 3); O = P0[mat]; tag = np.zeros(len(T), int); A = np.concatenate([P, N, U, O], 1); extra = {}
        for a, b, t in own.get(mat, []): tag[(T[:, 0] >= a) & (T[:, 0] < b)] = t if t else 255
        for p in parts:
            if mat in p['skip']: continue
            F = np.stack([f(O, P) for f in p['fields']], 1); G = F[T]; hit = (tag == 0) & (G.min(1) < 0).all(1); whole = hit & (G.max(1) < -GAP).all(1); tag[whole] = p['tag']; cutme = np.nonzero(hit & ~whole)[0]; tag[cutme] = -1; na = A.shape[1]
            for t in cutme:
                poly = [np.concatenate([A[v], F[v]]) for v in T[t]]; keep = poly; rest = []
                for q in range(F.shape[1]):
                    keep, hi = clip(keep, na + q, 0.)
                    if hi: rest.append(hi)
                    if not keep: break
                if keep:
                    for q in range(F.shape[1]):
                        keep, _ = clip(keep, na + q, -GAP)
                        if not keep: break
                for who, ps in ((p['tag'], [keep] if keep else []), (0, rest)):
                    for g in ps:
                        for j in range(1, len(g) - 1): extra.setdefault(who, []).append((g[0][:na], g[j][:na], g[j + 1][:na]))
            # what a cut left for the body can still belong to the next part
            if extra.get(0) and p is not parts[-1]: E = np.array(extra.pop(0)).reshape(-1, na); k = len(A); A = np.concatenate([A, E]); P, O = A[:, :3], A[:, 8:11]; T = np.concatenate([T, np.arange(k, k + len(E)).reshape(-1, 3)]); tag = np.concatenate([tag, np.zeros(len(E) // 3, int)])
        tag[tag == 255] = 0; VA, VT, VI = [], [], []; k = 0
        for w in sorted(set(tag[tag >= 0]) | set(extra)):
            tri = T[tag == w]; u, inv = np.unique(tri, return_inverse=True); V = A[u]; J = inv.reshape(-1, 3)
            if w in extra: E = np.array(extra[w]).reshape(-1, A.shape[1]); r, i1, i2 = np.unique(np.round(E, 5), axis=0, return_index=True, return_inverse=True); J = np.concatenate([J, i2.reshape(-1, 3) + len(V)]); V = np.concatenate([V, E[i1]])
            VA.append(V); VT.append(np.full(len(V), w)); VI.append(J + k); k += len(V)
        A = np.concatenate(VA); d[0], d[1], d[2], d[3], d[4] = [A[:, :3]], [A[:, 3:6]], [A[:, 6:8]], [np.concatenate(VI).reshape(-1)], len(A); m.tags[mat] = np.concatenate(VT)
    # the inner side of each lid and back door
    for p in parts:
        if p['kind'] == 'door': continue
        for mat in ('paint', 'cargo', 'vinyl', 'canvas'):
            if mat not in m.p: continue
            d = m.p[mat]; P, N, U, I = (np.concatenate(q) for q in d[:4]); T = I.reshape(-1, 3); T = T[m.tags[mat][T[:, 0]] == p['tag']]
            if not len(T): continue
            u, inv = np.unique(T, return_inverse=True); N_ = N[u] / np.maximum(np.linalg.norm(N[u], axis=1, keepdims=True), 1e-9); to = 'liner'
            if to not in m.p: m.tags[to] = np.zeros(0, int)
            m.add(to, P[u] - N_ * .022, -N_, U[u], inv.reshape(-1, 3)[:, [0, 2, 1]].reshape(-1)); m.tags[to] = np.concatenate([m.tags[to], np.full(len(u), p['tag'])])

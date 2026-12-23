"""Armor and ram bars for the tow truck, fitted to the finished body in assets/cars/tow.glb. Writes assets/cars/tow_rig.glb with the nodes armor1-3
(each adds to the one before) and ram1-3 (one replaces the other). Run from the project root after tools/build-cars.py."""
import importlib.util, json, struct, numpy as np
sp = importlib.util.spec_from_file_location('cars', 'tools/build-cars.py'); cars = importlib.util.module_from_spec(sp); sp.loader.exec_module(cars); Mesh, write_glb = cars.Mesh, cars.write_glb


def read(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; g = json.loads(b[20:20 + n]); d = b[28 + n:]
    def acc(i):
        a = g['accessors'][i]; v = g['bufferViews'][a['bufferView']]; k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]; q = np.frombuffer(d, {5126: '<f4', 5125: '<u4', 5121: 'u1'}[a['componentType']], a['count'] * k, v.get('byteOffset', 0)); return q.reshape(-1, k) if k > 1 else q
    nd = next(q for q in g['nodes'] if q['name'] == 'body')
    return {g['materials'][q['material']]['name']: (acc(q['attributes']['POSITION']), acc(q['attributes']['TEXCOORD_0']), acc(q['attributes']['NORMAL']), acc(q['indices']).reshape(-1, 3)) for q in g['meshes'][nd['mesh']]['primitives']}


B = read('assets/cars/tow.glb')


def outer(z, y, mats):
    """How far out the right side of the body reaches at a height and place along the truck."""
    best = -9.
    for m in mats:
        P, _, _, I = B[m]; T = P[I]; T = T[(T[:, :, 0].min(1) > .6) & (T[:, :, 2].min(1) <= z) & (T[:, :, 2].max(1) >= z) & (T[:, :, 1].min(1) <= y) & (T[:, :, 1].max(1) >= y)]
        if not len(T): continue
        a, b, c = (T[:, i][:, [2, 1]] for i in range(3)); v0, v1, v2 = b - a, c - a, np.array([z, y]) - a; d = v0[:, 0] * v1[:, 1] - v1[:, 0] * v0[:, 1]; ok = np.abs(d) > 1e-10; d = np.where(ok, d, 1)
        u = (v2[:, 0] * v1[:, 1] - v1[:, 0] * v2[:, 1]) / d; w = (v0[:, 0] * v2[:, 1] - v2[:, 0] * v0[:, 1]) / d; hit = ok & (u >= -1e-6) & (w >= -1e-6) & (u + w <= 1 + 1e-6)
        if hit.any(): best = max(best, float((T[:, 0, 0] + u * (T[:, 1, 0] - T[:, 0, 0]) + w * (T[:, 2, 0] - T[:, 0, 0]))[hit].max()))
    return best


def surface(z0, z1, y0, y1, mats, clear):
    """A smooth sheet that follows the body there and stays clear of everything on it."""
    Z, Y = np.meshgrid(np.linspace(z0, z1, 15), np.linspace(y0, y1, 17), indexing='ij'); X = np.array([outer(a, b, mats) for a, b in zip(Z.ravel(), Y.ravel())]); ok = X > 0; zc, yc = (z0 + z1) / 2, (y0 + y1) / 2
    base = lambda z, y: np.stack([np.ones_like(z), z - zc, (z - zc)**2, y - yc, (y - yc)**2, (y - yc)**3], -1); A = base(Z.ravel()[ok], Y.ravel()[ok]); k = np.linalg.lstsq(A, X[ok], rcond=None)[0]; up = float(np.max(X[ok] - A @ k)) + clear
    return lambda z, y: base(np.asarray(z, float), np.asarray(y, float)) @ k + up


def quad(m, mat, a, b, c, d, out):
    G = np.array([[a, d], [b, c]], float); n = np.cross(G[1, 0] - G[0, 0], G[0, 1] - G[0, 0]); n = n / max(np.linalg.norm(n), 1e-9); n = n if n @ np.asarray(out, float) > 0 else -n; m.grid(mat, G, None, None, False, np.broadcast_to(n, G.shape).copy())


def plate(m, mat, s, f, z0, z1, y0, y1, r, t, edge='rig_edge', cut=None):
    """A steel sheet with round corners laid on a surface, on one side of the truck (s). The rim shows bright where the paint has worn off."""
    v = np.concatenate([y0 + r * (1 - np.cos(np.linspace(0, np.pi / 2, 6))), np.linspace(y0 + r, y1 - r, 12)[1:-1], y1 - r * (1 - np.cos(np.linspace(np.pi / 2, 0, 6)))]); d = np.maximum(np.maximum(y0 + r - v, v - (y1 - r)), 0); ins = r - np.sqrt(np.maximum(r * r - d * d, 0))
    a = z0 + ins; b = z1 - ins
    if cut: a = np.maximum(a, np.array([cut(q) for q in v]) + ins)
    U = np.linspace(0, 1, 14); Z = a[:, None] + (b - a)[:, None] * U; Y = np.repeat(v[:, None], 14, 1); X = f(Z, Y) + t; G = np.stack([s * X, Y, Z], -1); N = np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1)); N = N / np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9); N *= np.sign(N[..., :1]) * s; N[~np.isfinite(N)] = 0
    m.grid(mat, G, np.stack([Z, Y], -1), None, False, N)
    rim = np.concatenate([G[:, 0], G[-1, 1:], G[::-1, -1][1:], G[0, ::-1][1:]]); mid = rim.mean(0); lip = rim - (rim - mid) * [0, .004, .004] + [s * .0012, 0, 0]
    for p, q, e, g in zip(rim[:-1], rim[1:], lip[:-1], lip[1:]):
        o = (p + q) / 2 - mid; o[0] = 0; back = np.array([s * (t + .004), 0, 0]); quad(m, edge, p, q, q - back, p - back, o)
    return rim


def bolt(m, p, axis, r=.011, h=.007):
    """A round-headed carriage bolt on a washer."""
    axis = np.asarray(axis, float); axis = axis / np.linalg.norm(axis); a = np.cross(axis, [0, 1., .1]); a /= np.linalg.norm(a); b = np.cross(axis, a); e = np.linspace(0, 2 * np.pi, 11); ring = lambda q, k: np.asarray(p) + axis * k + (np.cos(e)[:, None] * a + np.sin(e)[:, None] * b) * q; nr = np.cos(e)[:, None] * a + np.sin(e)[:, None] * b
    m.grid('rig_edge', np.stack([ring(r * 1.45, 0), ring(r * 1.45, .002), ring(r, .002)]), None, None, False, np.stack([nr, (nr + axis) / 1.41, np.broadcast_to(axis, nr.shape)]))
    m.grid('rig_edge', np.stack([ring(r, .002), ring(r * .92, h * .6), ring(r * .55, h * .92), ring(1e-4, h)]), None, None, False, np.stack([nr, (nr + axis) / 1.41, axis + nr * .4, np.broadcast_to(axis, nr.shape)]))


def beam(m, mat, plan, sec, skip=()):
    """Steel folded from plate: a closed section (out, up) carried along a line of points (x, z) seen from above, mitred at the bends and closed at both ends."""
    P = np.asarray(plan, float); d = np.diff(P, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); n = np.stack([d[:, 1], -d[:, 0]], -1); M = []
    for i in range(len(P)):
        a, b = n[max(i - 1, 0)], n[min(i, len(n) - 1)]; q = a + b; q /= np.linalg.norm(q); M.append(q / max(q @ a, .5))
    S = np.asarray(sec, float); at = lambda i, k: np.array([P[i][0] + M[i][0] * S[k][0], S[k][1], P[i][1] + M[i][1] * S[k][0]]); c = S.mean(0); K = len(S)
    for k in range(K):
        if k in skip: continue
        j = (k + 1) % K; e = S[j] - S[k]; o = np.array([e[1], -e[0]]); o = o if o @ ((S[k] + S[j]) / 2 - c) > 0 else -o
        for i in range(len(P) - 1): quad(m, mat, at(i, k), at(i + 1, k), at(i + 1, j), at(i, j), [n[i][0] * o[0], o[1], n[i][1] * o[0]])
    for i, sg in ((0, -1), (len(P) - 1, 1)):
        t = d[min(i, len(d) - 1)] * sg; mid = np.mean([at(i, k) for k in range(K)], 0)
        for k in range(K): quad(m, mat, at(i, k), at(i, (k + 1) % K), mid, mid, [t[0], 0, t[1]])


def section(h0, h1, deep, c): return [(0, h0 + c), (0, h1 - c), (-c, h1), (-deep, h1), (-deep, h0), (-c, h0)]  # folded edges top and bottom


def loft(m, mat, x0, x1, prof):
    """A plate cut to a profile (z, y), standing upright between two x: brackets and gussets."""
    P = np.asarray(prof, float); c = P.mean(0)
    for x, s in ((x0, -1), (x1, 1)):
        for i in range(len(P)): a, b = P[i], P[(i + 1) % len(P)]; quad(m, mat, [x, a[1], a[0]], [x, b[1], b[0]], [x, c[1], c[0]], [x, c[1], c[0]], [s, 0, 0])
    for i in range(len(P)):
        a, b = P[i], P[(i + 1) % len(P)]; o = np.array([b[1] - a[1], -(b[0] - a[0])]); o = o if o @ ((a + b) / 2 - c) > 0 else -o; quad(m, mat, [x0, a[1], a[0]], [x1, a[1], a[0]], [x1, b[1], b[0]], [x0, b[1], b[0]], [0, o[1], o[0]])


SIDES = (1, -1); ZF, ZR = -1.57, -.49  # the front door
a1, a2, a3 = Mesh(), Mesh(), Mesh()

# --- armor 1: a guard folded round the step tank below the door, hung on the frame, with a tread on top and slots to let the water out
P = np.concatenate([B[q][0] for q in ('trim', 'grate', 'chrome', 'steel')]); low = P[(P[:, 0] > .9) & (P[:, 2] > -1.45) & (P[:, 2] < -.35) & (P[:, 1] < .60)]; xo = float(low[:, 0].max()) + .018; yb = float(low[:, 1].min()) - .03
sec = [(xo - .012, .575), (xo, .555), (xo, yb + .13), (xo - .13, yb)]; za, zb = -1.62, -.20; Z = np.array([za, za + .05, zb - .05, zb]); inset = np.array([.05, 0, 0, .05])
for s in SIDES:
    for w in (0., .007):
        for (xa, ya), (xb, y_b) in zip(sec[:-1], sec[1:]):
            for i in range(3): o = np.array([s * (ya - y_b), (xb - xa), 0]) * (1 if w == 0 else -1); quad(a1, 'rig' if w == 0 else 'under', [s * (xa - inset[i] - w), ya, Z[i]], [s * (xa - inset[i + 1] - w), ya, Z[i + 1]], [s * (xb - inset[i + 1] - w), y_b, Z[i + 1]], [s * (xb - inset[i] - w), y_b, Z[i]], o + [1e-6 * s, 0, 0])
    a1.tube('rig_edge', [[s * (sec[-1][0]), yb, Z[1]], [s * sec[-1][0], yb, Z[2]]], .006, 6)
    for zz in np.linspace(za + .16, zb - .16, 5): a1.rbox('under', (s * (xo + .0005), (yb + .13 + .555) / 2 - .01, zz), (.003, .05, .15), .0014, k=4)  # drain slots, seen as dark holes
    for zz in (za + .10, (za + zb) / 2, zb - .10): bolt(a1, (s * xo, .535, zz), (s, 0, 0)); a1.rbox('rig', (s * (xo - .09), .60, zz), (.17, .012, .06), .004)
    a1.rbox('grate', (s * (xo - .055), .580, (za + zb) / 2), (.115, .014, zb - za - .12), .004)

# --- armor 2: steel skins on the doors, bent to their shape and painted with the truck, on a row of bolts; and a skid plate between the front wheels
MATS = ('paint', 'trim', 'steel'); fd = surface(ZF + .05, ZR - .05, .66, 1.28, MATS, .003)
for s in SIDES:
    plate(a2, 'paint', s, fd, ZF + .055, ZR - .045, .655, 1.300, .045, .006)
    for y in (.685, .98, 1.27):
        for zz in np.linspace(ZF + .085, ZR - .075, 6) if y != .98 else (ZF + .085, ZR - .075): bolt(a2, (s * float(fd(zz, y) + .006), y, zz), (s, 0, 0), .009, .006)
loft(a2, 'rig', -.62, .62, [(-3.20, .60), (-3.20, .588), (-2.74, .30), (-2.10, .30), (-2.10, .312), (-2.735, .312)])

# --- armor 3: framed wire mesh over the side windows, standing off the glass on brackets, and over the rear window
Gp = B['glass'][0]; W = Gp[Gp[:, 0] > .8]; ys = np.linspace(W[:, 1].min(), W[:, 1].max(), 9); lo = []; hi = []
for y in ys: q = W[np.abs(W[:, 1] - y) < .06]; lo.append(q[:, 2].min()); hi.append(q[:, 2].max())
lo_, hi_ = np.polyfit(ys, lo, 1), np.polyfit(ys, hi, 1); front = lambda y: float(np.polyval(lo_, y)) - .012; rear = lambda y: float(np.polyval(hi_, y)) + .012; fg = surface(-1.36, -.34, ys[0], ys[-1], ('glass', 'paint', 'trim'), .020); y0, y1 = ys[0] - .012, ys[-1] + .012
for s in SIDES:
    pt = lambda y, zz: [s * float(fg(zz, y)), y, zz]
    ring = [pt(y, front(y)) for y in np.linspace(y0, y1, 5)] + [pt(y1, zz) for zz in np.linspace(front(y1), rear(y1), 6)[1:-1]] + [pt(y, rear(y)) for y in np.linspace(y1, y0, 5)] + [pt(y0, zz) for zz in np.linspace(rear(y0), front(y0), 6)[1:-1]]
    a3.tube('rig', ring, .0095, 8, True)
    for zz in np.arange(front(y0) + .05, rear(y0) - .02, .052):
        top = y1 if zz > front(y1) else np.interp(zz, [front(y0), front(y1)], [y0, y1]); a3.tube('rig', [pt(y, zz) for y in np.linspace(y0, top, 4)], .0021, 5)
    for y in np.arange(y0 + .05, y1 - .02, .052): a3.tube('rig', [[q[0] + s * .004, q[1], q[2]] for q in (pt(y, zz) for zz in np.linspace(front(y), rear(y), 4))], .0021, 5)
    for y, zz in ((y0, front(y0) + .10), (y0, rear(y0) - .08), (y1, front(y1) + .08), (y1, rear(y1) - .08)):
        up = .030 if y == y1 else -.030; q = pt(y, zz); a3.rbox('rig', (q[0] - s * .012, y + up * .6, zz), (.020, .050, .034), .003); bolt(a3, (q[0] - s * .002, y + up, zz), (s, 0, 0), .007, .005)
R = Gp[(np.abs(Gp[:, 0]) < .8) & (Gp[:, 2] > -.6)]
if len(R):
    x1, ya, yb_ = float(np.abs(R[:, 0]).max()), float(R[:, 1].min()), float(R[:, 1].max()); zz = lambda y: float(np.interp(y, [ya, yb_], [R[np.abs(R[:, 1] - ya) < .05][:, 2].max(), R[np.abs(R[:, 1] - yb_) < .05][:, 2].max()])) + .03
    a3.tube('rig', [[-x1, ya, zz(ya)], [x1, ya, zz(ya)], [x1, yb_, zz(yb_)], [-x1, yb_, zz(yb_)]], .0095, 8, True)
    for x in np.arange(-x1 + .05, x1 - .02, .052): a3.tube('rig', [[x, ya, zz(ya)], [x, yb_, zz(yb_)]], .0021, 5)
    for y in np.arange(ya + .05, yb_ - .02, .052): a3.tube('rig', [[-x1, y, zz(y) + .004], [x1, y, zz(y) + .004]], .0021, 5)

# --- ram bars: a bumper folded from plate in front of the old one, with rubber push pads; each stage is deeper and better braced
Pp, Pu, Pn, Pi = B['plate']; fr = np.nonzero(Pp[:, 2] < 0)[0]


def ram(n):
    m = Mesh(); h0, h1 = {1: (.50, .80), 2: (.47, .82), 3: (.43, .84)}[n]; F = -3.66 - .02 * n; w = .80; e = 1.075; back = -3.36
    plan = [(-e, back), (-w, F), (w, F), (e, back)]; beam(m, 'rig', plan, section(h0, h1, .085, .030))
    m.tube('rig_edge', [[x, h0 + .004, z] for x, z in plan], .0045, 6)  # the lower edge, scraped bare
    # number plate moved onto the beam
    P = Pp[fr].astype(float).copy(); P[:, 1] += (h0 + h1) / 2 - P[:, 1].mean(); P[:, 2] = F - .012; idx = {v: i for i, v in enumerate(fr)}; T = np.array([[idx[v] for v in t] for t in Pi if all(v in idx for v in t)]); m.add('plate', P, Pn[fr], Pu[fr], T.reshape(-1)); m.rbox('rig', (0, (h0 + h1) / 2, F - .004), (P[:, 0].max() * 2 + .03, .185, .012), .005)
    px, pw = .40, .13; t0, t1 = h0 - .03, {1: .94, 2: 1.02, 3: 1.04}[n]
    for x in (-px, px):
        loft(m, 'rig', x - pw / 2, x + pw / 2, [(F - .012, t0 + .04), (F - .012, t1 - .04), (F + .02, t1), (F + .10, t1), (F + .10, h1 - .01), (F + .02, h1 - .01), (F + .02, t0)])
        m.rbox('rubber', (x, (t0 + t1) / 2, F - .034), (pw - .02, t1 - t0 - .09, .046), .014, k=4)
        for q in np.arange(t0 + .085, t1 - .07, .045): m.rbox('rubber', (x, q, F - .059), (pw - .036, .024, .012), .005)
        for y in (t0 + .025, t1 - .025): bolt(m, (x, y, F - .013), (0, 0, -1), .010, .008)
        for g in (-.045, .045): loft(m, 'rig', x + g - .005, x + g + .005, [(F + .09, t1 - .02), (F + .09, h1 - .02), (back + .06, h1 - .02), (back + .06, h1 + .02)])  # gussets back to the frame
    for x in (-.64, .64):  # shackle through a welded eye
        yc = h0 + .10; loft(m, 'rig', x - .012, x + .012, [(F + .01, yc + .055), (F - .05, yc + .035), (F - .066, yc), (F - .05, yc - .035), (F + .01, yc - .055)])
        a = np.linspace(-.5, np.pi + .5, 14); m.tube('rig_edge', np.stack([x + .036 * np.cos(a) * (1 + .15 * np.sin(a)), yc - .012 - .070 * np.sin(a) * 1.0, np.full(14, F - .046) - .012 * np.sin(a)], -1), .0085, 8); m.tube('rig_edge', [[x - .046, yc + .006, F - .045], [x + .046, yc + .006, F - .045]], .0080, 8)
    if n > 1:  # a hoop of heavy pipe over the beam, tied into the uprights
        r = .030 if n == 2 else .036; yt = t1 - .03; zt = F + .055
        m.tube('rig', [[-.93, h1 - .03, back - .145], [-.90, yt - .05, back - .150], [-.80, yt, zt], [.80, yt, zt], [.90, yt - .05, back - .150], [.93, h1 - .03, back - .145]], r, 14)
        for x in (-.60, .60):  # a pair of round working lamps behind the hoop
            c_ = (x, h1 + .075, F + .075); m.disc('trim', (c_[0], c_[1], c_[2] + .050), .066, .050, 24); m.disc('chrome', (c_[0], c_[1], c_[2] + .004), .064, .012, 24); m.disc('lamp_head', (c_[0], c_[1], c_[2] - .004), .055, .014, 24); m.rbox('rig', (c_[0], h1 + .006, c_[2] + .03), (.05, .016, .05), .004)
    if n > 2:  # rubber along the face, wings that cover the corners, and a skid plate that throws things under rather than up
        for y in (h0 + .085, h1 - .085):
            for x0_, x1_ in ((-.77, -.70), (-.56, -.48), (-.31, -.18), (.18, .31), (.48, .56), (.70, .77)): m.rbox('rubber', ((x0_ + x1_) / 2, y, F - .010), (x1_ - x0_, .055, .030), .010)
        for s in SIDES:
            c1 = np.array([s * w, F]); c2 = np.array([s * e, back]); u = (c2 - c1) / np.linalg.norm(c2 - c1); nn = np.array([u[1] * s, -u[0] * s]); nn = nn if nn[1] < 0 else -nn
            for k in (.25, .75): q = c1 + (c2 - c1) * k + nn * .001; bolt(m, (q[0], h1 - .07, q[1]), (nn[0], 0, nn[1]), .012, .009); bolt(m, (q[0], h0 + .07, q[1]), (nn[0], 0, nn[1]), .012, .009)
            m.tube('rig', [[s * .86, yt - .035, back - .16], [s * .70, h1 + .02, back + .02], [s * .62, h1 - .06, back + .10]], .020, 10)
        beam(m, 'rig', [(-.74, F + .03), (.74, F + .03)], [(0, h0 + .01), (-.012, h0 + .01), (-.262, .30), (-.250, .292)])
    else:
        for x in (-.55, .55): m.rbox('rig', (x, h0 + .10, (F + back) / 2 + .03), (.10, .14, back - F - .02), .008)
    return m


nodes = [(f'armor{i + 1}', q, (0, 0, 0)) for i, q in enumerate((a1, a2, a3))] + [(f'ram{i}', ram(i), (0, 0, 0)) for i in (1, 2, 3)]
print(write_glb('assets/cars/tow_rig.glb', nodes), 'triangles')
for name, m, _ in nodes: Q = np.concatenate([np.concatenate(d[0]) for d in m.p.values()]); print(name, Q.min(0).round(2), Q.max(0).round(2), 'finite', np.isfinite(Q).all(), sorted(m.p))

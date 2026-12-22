"""Generates the fictional 1980s/90s vehicles as GLB files plus cars.json (axles, seats, lamps, door seams). Run from the project root.
Car space: +X right, +Y up, front faces -Z, origin on the ground at the body centre."""
import numpy as np, json, struct, os
OUT = 'assets/cars'; os.makedirs(OUT, exist_ok=True)
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a + 1e-9), 0, 1))
class Mesh:
    def __init__(s): s.p = {}
    def add(s, mat, P, N, UV, I):
        d = s.p.setdefault(mat, [[], [], [], [], 0]); d[0].append(np.asarray(P, float)); d[1].append(np.asarray(N, float)); d[2].append(np.asarray(UV, float)); d[3].append(np.asarray(I, int) + d[4]); d[4] += len(P)
    def grid(s, mat, G, UV=None, keep=None, flip=False, N=None):
        """G: (n,m,3) smooth grid. Faces are wound so that du x dv points outward unless flip."""
        n, m = G.shape[:2]
        if N is None:
            du = np.gradient(G, axis=0); dv = np.gradient(G, axis=1); N = np.cross(du, dv); l = np.linalg.norm(N, axis=2, keepdims=True); N = N / np.maximum(l, 1e-9)
        if flip: N = -N
        if UV is None: UV = np.stack([G[..., 2], G[..., 1]], -1)
        i, j = np.meshgrid(np.arange(n - 1), np.arange(m - 1), indexing='ij'); a = i * m + j; q = np.stack([a, a + m, a + m + 1, a, a + m + 1, a + 1], -1)
        if flip: q = q[..., [0, 2, 1, 3, 5, 4]]
        if keep is not None: q = q[keep]
        # glTF front faces are counter-clockwise
        s.add(mat, G.reshape(-1, 3), N.reshape(-1, 3), UV.reshape(-1, 2), q.reshape(-1))
    def rbox(s, mat, c, size, r=.02, rot=None, k=3, taper=None):
        """Rounded box. taper=(sx,sz) scales the top face."""
        h = np.array(size) / 2; r = min(r, h.min() * .98); inner = h - r
        for ax in range(3):
            for sg in (1, -1):
                u, v = (ax + 1) % 3, (ax + 2) % 3
                def line(H): e = np.sin(np.linspace(0, np.pi / 4, k)) * r / np.sin(np.pi / 4); return np.concatenate([-H + 0 * e - (-(H - (H - r))) * 0 - (r - e)[::-1] * 0 - e[::-1] + 0, H + e]) if H > 0 else np.concatenate([-e[::-1], e])
                U, V = np.meshgrid(line(inner[u]), line(inner[v]), indexing='ij'); Q = np.zeros(U.shape + (3,)); Q[..., u] = U; Q[..., v] = V; Q[..., ax] = sg * h[ax]
                b = np.clip(Q, -inner, inner); d = Q - b; d /= np.maximum(np.linalg.norm(d, axis=-1, keepdims=True), 1e-9); G = b + d * r; N = d
                if taper is not None: t = (G[..., 1] / size[1] + .5)[..., None]; G = G * np.concatenate([1 + (taper[0] - 1) * t, np.ones_like(t), 1 + (taper[1] - 1) * t], -1)
                if rot is not None: G = G @ rot.T; N = N @ rot.T
                UV = np.stack([Q[..., u], Q[..., v]], -1); s.grid(mat, G + np.array(c), UV, None, sg < 0, N if sg > 0 else -N)
    def disc(s, mat, c, r, depth, seg=28):
        """Round lamp facing forward (-Z), slightly domed."""
        t = Mesh(); t.lathe(mat, [(0, r), (depth * .6, r * .98), (depth * .9, r * .75), (depth, .001)], seg)
        for q, (P, N, U, I, _) in t.p.items():
            f = lambda A: np.concatenate(A) @ np.array([[0, 0, -1.], [0, 1, 0], [1, 0, 0]]); s.add(q, f(P) + np.array(c), f(N), np.concatenate(U), np.concatenate(I))
    def tube(s, mat, path, r, seg=10, closed=False):
        P = np.asarray(path, float); T = np.gradient(P, axis=0) if not closed else np.roll(P, -1, 0) - np.roll(P, 1, 0); T /= np.linalg.norm(T, axis=1, keepdims=True); up = np.array([0, 1., 0]) if abs(T[:, 1]).mean() < .8 else np.array([1., 0, 0])
        if closed: P = np.vstack([P, P[:1]]); T = np.vstack([T, T[:1]])
        A = np.cross(T, up); A /= np.maximum(np.linalg.norm(A, axis=1, keepdims=True), 1e-9); B = np.cross(A, T); a = np.linspace(0, 2 * np.pi, seg + 1); N = np.cos(a)[None, :, None] * A[:, None] + np.sin(a)[None, :, None] * B[:, None]
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); UV = np.stack(np.meshgrid(L, a * r, indexing='ij'), -1); s.grid(mat, P[:, None] + N * r, UV, None, True, -N)
    def lathe(s, mat, prof, seg=40, c=(0, 0, 0), flip=False):
        """prof: (x along axle, radius)."""
        pr = np.asarray(prof, float); a = np.linspace(0, 2 * np.pi, seg + 1); G = np.zeros((len(pr), seg + 1, 3)); G[..., 0] = pr[:, None, 0]; G[..., 1] = pr[:, None, 1] * np.cos(a); G[..., 2] = pr[:, None, 1] * np.sin(a)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pr, axis=0), axis=1))]); UV = np.stack(np.meshgrid(L, a / (2 * np.pi), indexing='ij'), -1); s.grid(mat, G + np.array(c), UV, None, flip)
def write_glb(path, nodes):
    buf = bytearray(); bv = []; acc = []; mats = []; meshes = []; ns = []
    def put(a, tgt, typ, ct, mm=False):
        while len(buf) % 4: buf.append(0)
        o = len(buf); buf.extend(a.tobytes()); bv.append(dict(buffer=0, byteOffset=o, byteLength=a.nbytes, target=tgt)); d = dict(bufferView=len(bv) - 1, componentType=ct, count=len(a) if typ != 'SCALAR' else a.size, type=typ)
        if mm: d['min'] = a.min(0).tolist(); d['max'] = a.max(0).tolist()
        acc.append(d); return len(acc) - 1
    for name, m, pos in nodes:
        pr = []
        for mat, (P, N, U, I, _) in m.p.items():
            if mat not in mats: mats.append(mat)
            P = np.concatenate(P).astype('<f4'); N = np.concatenate(N); N = (N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)).astype('<f4'); U = np.concatenate(U).astype('<f4'); I = np.concatenate(I)
            t = I.reshape(-1, 3); ar = np.linalg.norm(np.cross(P[t[:, 1]] - P[t[:, 0]], P[t[:, 2]] - P[t[:, 0]]), axis=1); t = t[ar > 1e-9]
            fn = np.cross(P[t[:, 1]] - P[t[:, 0]], P[t[:, 2]] - P[t[:, 0]]); bad = (fn * N[t].sum(1)).sum(1) < 0; t[bad] = t[bad][:, [0, 2, 1]]
            pr.append(dict(attributes=dict(POSITION=put(P, 34962, 'VEC3', 5126, True), NORMAL=put(N, 34962, 'VEC3', 5126), TEXCOORD_0=put(U, 34962, 'VEC2', 5126)), indices=put(t.reshape(-1).astype('<u4'), 34963, 'SCALAR', 5125), material=mats.index(mat)))
        meshes.append(dict(name=name, primitives=pr)); ns.append(dict(name=name, mesh=len(meshes) - 1, translation=[float(v) for v in pos]))
    while len(buf) % 4: buf.append(0)
    g = dict(asset=dict(version='2.0', generator='dead-hook build-cars'), scene=0, scenes=[dict(nodes=list(range(len(ns))))], nodes=ns, meshes=meshes, materials=[dict(name=m, pbrMetallicRoughness=dict(roughnessFactor=.5)) for m in mats], accessors=acc, bufferViews=bv, buffers=[dict(byteLength=len(buf))])
    j = json.dumps(g).encode(); j += b' ' * (-len(j) % 4); open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(buf)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(buf), b'BIN\0') + buf); return sum(a['count'] for a in acc if a['type'] == 'SCALAR') // 3
def rx(a): c, s = np.cos(a), np.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
CARS = dict(
    sedan=dict(L=5.35, hw=.97, yr=1.43, belt=.95, hood=.90, nose=.80, deck=.95, tail=.90, rock=.24, ax=(.98, 3.93), s=(1.78, 2.42, 3.72, 4.32), wr=.70, R=.335, doors=(1.86, 2.86, 3.80), pill=(.45,), trim='chrome', lamps='quad'),
    coupe=dict(L=5.10, hw=.95, yr=1.30, belt=.90, hood=.86, nose=.74, deck=.93, tail=.86, rock=.20, ax=(.95, 3.70), s=(1.88, 2.66, 3.45, 4.30), wr=.64, R=.335, doors=(1.96, 3.32), pill=(.64,), trim='dark', lamps='slim'),
    hatch=dict(L=4.05, hw=.82, yr=1.38, belt=.89, hood=.85, nose=.72, deck=.93, tail=.90, rock=.21, ax=(.76, 3.22), s=(1.22, 1.92, 3.35, 3.93), wr=.60, R=.285, doors=(1.36, 2.55), pill=(.55,), trim='black', lamps='quad'),
    suv=dict(L=4.85, hw=.94, yr=1.80, belt=1.12, hood=1.08, nose=.98, deck=1.12, tail=1.10, rock=.38, ax=(.88, 3.62), s=(1.50, 1.98, 4.62, 4.80), wr=.78, R=.375, doors=(1.62, 2.55, 3.40), pill=(.31, .60), trim='black', lamps='quad'),
    van=dict(L=5.30, hw=.99, yr=2.12, belt=1.20, hood=1.06, nose=.95, deck=1.20, tail=1.18, rock=.34, ax=(.82, 4.10), s=(.86, 1.48, 5.16, 5.26), wr=.86, R=.355, doors=(1.02, 2.02), pill=(.23,), trim='black', lamps='quad', panel=True),
    tow=dict(L=6.50, hw=1.04, yr=2.02, belt=1.28, hood=1.22, nose=1.10, deck=1.02, tail=1.02, rock=.46, ax=(1.02, 4.78), s=(1.62, 2.12, 3.02, 3.14), wr=.84, R=.42, doors=(1.74, 2.82), pill=(), trim='chrome', lamps='quad', truck=True),
    wagon=dict(L=5.45, hw=.98, yr=1.46, belt=.96, hood=.92, nose=.82, deck=.96, tail=.94, rock=.25, ax=(1.00, 3.95), s=(1.80, 2.42, 5.02, 5.36), wr=.72, R=.335, doors=(1.88, 2.88, 3.82), pill=(.30, .60), trim='chrome', lamps='quad', grille='egg', tails='tall', hubs='cover'),
    luxury=dict(L=5.72, hw=.99, yr=1.42, belt=.97, hood=.94, nose=.86, deck=.97, tail=.93, rock=.24, ax=(1.02, 4.12), s=(2.05, 2.66, 4.00, 4.42), wr=.73, R=.345, doors=(2.12, 3.10, 4.02), pill=(.47,), trim='chrome', lamps='wide', grille='tall', tails='tall', hubs='wire'),
    compact=dict(L=4.28, hw=.83, yr=1.38, belt=.90, hood=.87, nose=.76, deck=.92, tail=.88, rock=.22, ax=(.80, 3.28), s=(1.30, 1.88, 3.14, 3.58), wr=.63, R=.290, doors=(1.42, 2.26, 3.02), pill=(.46,), trim='black', lamps='wide', grille='bars', tails='block', hubs='steel'),
    euro=dict(L=4.52, hw=.86, yr=1.39, belt=.91, hood=.88, nose=.74, deck=.93, tail=.87, rock=.21, ax=(.78, 3.42), s=(1.42, 2.02, 3.26, 3.78), wr=.64, R=.305, doors=(1.52, 2.42, 3.18), pill=(.46,), trim='black', lamps='round4', grille='twin', tails='block', hubs='mesh'),
    sports=dict(L=4.42, hw=.89, yr=1.24, belt=.83, hood=.80, nose=.64, deck=.88, tail=.86, rock=.17, ax=(.86, 3.34), s=(1.42, 2.30, 2.92, 3.96), wr=.58, R=.310, doors=(1.56, 2.78), pill=(.62,), trim='dark', lamps='popup', grille='slot', tails='full', hubs='star'),
    muscle=dict(L=4.95, hw=.96, yr=1.33, belt=.90, hood=.89, nose=.80, deck=.94, tail=.88, rock=.23, ax=(.94, 3.72), s=(1.98, 2.62, 3.36, 4.22), wr=.66, R=.345, doors=(2.06, 3.30), pill=(.66,), trim='chrome', lamps='round2', grille='bars', tails='full', hubs='star'),
    minivan=dict(L=4.48, hw=.90, yr=1.66, belt=1.02, hood=.96, nose=.84, deck=1.02, tail=1.00, rock=.27, ax=(.78, 3.62), s=(1.08, 1.76, 4.24, 4.44), wr=.76, R=.310, doors=(1.24, 2.16, 3.04), pill=(.30, .62), trim='black', lamps='wide', grille='bars', tails='tall', hubs='cover'),
    pickup=dict(L=5.20, hw=.95, yr=1.72, belt=1.10, hood=1.06, nose=.97, deck=1.08, tail=1.08, rock=.40, ax=(.88, 3.98), s=(1.54, 2.02, 2.92, 3.04), wr=.78, R=.370, doors=(1.66, 2.76), pill=(), trim='chrome', lamps='quad', grille='bars', tails='tall', hubs='steel', bed=True),
    step=dict(L=6.10, hw=1.06, yr=2.62, belt=1.34, hood=1.12, nose=1.02, deck=1.34, tail=1.32, rock=.44, ax=(.90, 4.62), s=(.74, 1.14, 5.98, 6.06), wr=.99, R=.385, doors=(.92, 1.86), pill=(.17,), trim='black', lamps='round2', grille='bars', tails='tall', hubs='steel', panel=True))
def build(name, c):
    m = Mesh(); L, hw, R = c['L'], c['hw'], c['R']; s1, s2, s3, s4 = c['s']; yb, yr, wr = c['belt'], c['yr'], c['wr']; wb = hw - .075; Ra = R + .075; z0 = L / 2; truck = c.get('truck', False); bed = c.get('bed', False); cabt = truck or bed
    S = np.unique(np.concatenate([np.linspace(0, .14, 9), np.linspace(.14, L - .14, 128), np.linspace(L - .14, L, 9), np.array([s1, s4])])); n = len(S)
    def width(s): e = np.minimum(s, L - s); return hw * (1 - .045 * (1 - sm(0, .9, s)) - .035 * (1 - sm(0, .9, L - s))) - .085 * (1 - np.sqrt(np.clip(1 - (1 - np.clip(e / .14, 0, 1))**2, 0, 1)))
    def top(s):
        f = c['nose'] + (c['hood'] - c['nose']) * np.sqrt(np.clip(s / s1, 0, 1)); r = c['deck'] + (c['tail'] - c['deck']) * sm(s4, L, s); y = np.where(s < s1, f, np.where(s > s4, r, yb + .0)); e = np.minimum(s, L - s); return y - .07 * (1 - np.sqrt(np.clip(1 - (1 - np.clip(e / .10, 0, 1))**2, 0, 1)))
    W, Y = width(S), top(S); cab = (S >= s1 - 1e-6) & (S <= s4 + 1e-6); rock = c['rock'] + .05 * (1 - sm(0, .5, S)) + .07 * (1 - sm(0, .7, L - S)); ns_, nc, nt = 30, 7, 14; r = .055
    G = np.zeros((n, ns_ + nc + nt, 3))
    for i in range(n):
        y = rock[i] + (Y[i] - r - rock[i]) * np.linspace(0, 1, ns_); t = np.linspace(0, 1, ns_); bulge = .032 * np.sin(np.pi * np.clip(t, 0, 1))**.8 - .05 * (1 - sm(0, .16, t)) - .012 * sm(.60, .64, t) * (1 - sm(.64, 1, t)) * 1.; x = W[i] - .03 + bulge - .012 * t
        xe = x[-1]; a = np.linspace(0, np.pi / 2, nc + 1)[1:]; cx = xe - r + r * np.cos(a); cy = Y[i] - r + r * np.sin(a); end = (wb - .02) if cab[i] else 0.; tx = np.linspace(cx[-1], end, nt + 1)[1:]; crown = 0 if cab[i] else (.028 if S[i] < s1 else .018); ty = Y[i] + crown * (1 - (tx / max(cx[-1], .1))**2) + (.010 * (sm(.50, .54, tx / W[i]) * (1 - sm(.6, .72, tx / W[i]))) if S[i] < s1 else 0)
        G[i, :, 0] = np.concatenate([x, cx, tx]); G[i, :, 1] = np.concatenate([y, cy, ty]); G[i, :, 2] = S[i] - z0
    keep = np.ones((n - 1, G.shape[1] - 1), bool)
    for ax in c['ax']:
        cz, cy = ax - z0, R + .015; side = slice(0, ns_ + 2); dz = G[:, side, 2] - cz; dy = G[:, side, 1] - cy; d = np.hypot(dz, dy * .97); near = (d < Ra + .028) & (d > 1e-6); inside = d < Ra - .02
        k = np.where(near, Ra / np.maximum(d, 1e-6), 1); G[:, side, 2] = cz + dz * k; G[:, side, 1] = np.where(near, cy + dy * k, G[:, side, 1]); G[:, side, 0] += np.where(near | (d < Ra + .09), .014 * (1 - np.clip((d - Ra) / .09, 0, 1)), 0)
        ins = inside[:-1, :-1] & inside[1:, :-1] & inside[:-1, 1:] & inside[1:, 1:]; keep[:, :ns_ + 1] &= ~ins
        a = np.linspace(-.25, np.pi + .25, 30); E = np.stack([np.stack([np.full_like(a, xx), np.maximum(cy + Ra * np.sin(a) * 1.0, rock.min() - .02), cz + Ra * np.cos(a)], -1) for xx in np.linspace(hw + .002, hw - .34, 5)], 0)
        for sx in (1, -1): Q = E.copy(); Q[..., 0] *= sx; m.grid('under', Q, None, None, sx > 0); m.grid('under', np.stack([Q[-1], Q[-1] * [1, 0, 1] + [0, .2, 0]], 0), None, None, sx < 0)
    truckbed = truck and True
    k2 = keep.copy()
    if truckbed: k2[S[:-1] >= s4 - 1e-6] = False
    if bed:  # the load bed: cut the top open behind the cab and line it
        k2[(S[:-1] >= s4 + .04) & (S[1:] <= L - .07), ns_ + nc + 1:] = False; b0, b1, bw, bf = s4 + .05 - z0, L - .08 - z0, hw - .135, c['rock'] + .26; bt = c['deck'] - .01
        m.rbox('grate', (0, bf, (b0 + b1) / 2), (bw * 2, .03, b1 - b0), .008); m.rbox('paint', (0, (bf + bt) / 2, b0), (bw * 2, bt - bf, .03), .008); m.rbox('paint', (0, (bf + bt) / 2, b1), (bw * 2, bt - bf, .03), .008)
        for sx in (1, -1):
            m.rbox('paint', (sx * bw, (bf + bt) / 2, (b0 + b1) / 2), (.03, bt - bf, b1 - b0), .008); m.rbox('trim', (sx * (bw + .04), bt + .02, (b0 + b1) / 2), (.10, .02, b1 - b0 + .02), .008); m.rbox('grate', (sx * (bw - .10), bf + .12, c['ax'][1] - z0), (.22, .24, .84), .05)
    for sx in (1, -1): Q = G.copy(); Q[..., 0] *= sx; m.grid('paint', Q, None, k2, sx > 0)
    # nose and tail panels
    for e, i in ((0, 0), (1, n - 1)):
        if truckbed and e: continue
        E = G[i]; F = np.stack([E, E * [0, 1, 1]], 0); full = np.concatenate([F * [1, 1, 1], (F * [-1, 1, 1])[::-1]], 0); m.grid('paint', full, None, None, bool(e), np.tile(np.array([0, 0, 1. if e else -1.]) * (-1 if e else 1), full.shape[:2] + (1,)))
    bz = np.linspace(.05, L - .05, 12); B = np.stack([np.stack([np.full(12, x), np.full(12, c['rock'] + .02), bz - z0], -1) for x in (-hw + .1, hw - .1)], 0); m.grid('under', B); m.grid('under', B + [0, .02, 0], None, None, True)
    # greenhouse
    def side(a, t, off=0.): zf = s1 + (s2 - s1) * t; zr = s4 + (s3 - s4) * t; x = wb + (wr - wb) * t**1.12 + .016 * np.sin(np.pi * t) - off; return np.stack([x, yb + (yr - .035 - yb) * t, zf + (zr - zf) * a - z0], -1)
    solid = c.get('panel', False); pw = .055 / (s4 - s1); cuts = [0, .11 if not solid else .10]; wins = []
    edges = [.085] + [p for p in c['pill']] + [1 - (.10 if not cabt else .09)]
    for j in range(len(edges) - 1): wins.append((edges[j] + (pw * .9 if j else 0), edges[j + 1] - pw * .9 if j < len(edges) - 2 else edges[j + 1]))
    A = [0.]; kind = []
    for j, (a, b) in enumerate(wins): A += [a, a + .008, b - .008, b]; kind += ['paint', 'trim', 'glass' if not (solid and j > 0) else 'paint', 'trim' if not (solid and j > 0) else 'paint']
    A.append(1.); kind.append('paint'); Tt = [0, .045, .065, .90, .925, 1.]
    for q, kd in enumerate(kind):
        for tq in range(5):
            mat = 'paint' if tq in (0, 4) else ('trim' if tq in (1, 3) else kd)
            if kd == 'paint': mat = 'paint'
            if kd == 'trim' and tq in (1, 2, 3): mat = 'trim'
            a, t = np.meshgrid(np.linspace(A[q], A[q + 1], 10 if kd in ('glass', 'paint') else 3), np.linspace(Tt[tq], Tt[tq + 1], 9 if tq == 2 else 3), indexing='ij'); g = side(a, t, .010 if mat == 'glass' else (.004 if mat == 'trim' else 0))
            for sx in (1, -1): m.grid(mat, g * [sx, 1, 1], None, None, sx > 0); 
            if mat == 'paint':
                for sx in (1, -1): m.grid('liner', side(a, t, .03) * [sx, 1, 1], None, None, sx < 0)
    def cross(front, a, t, off=0.): lo, hi = (s1, s2) if front else (s4, s3); z = lo + (hi - lo) * t; bow = (.13 if front else .09) * (1 - a * a) * (1 - .5 * t); x = a * (wb + (wr - wb) * t**1.12 + .016 * np.sin(np.pi * t)); return np.stack([x, yb + (yr - .035 - yb) * t + .035 * t * (1 - a * a) * 1. - off * .5, (z - bow + off if front else z + bow - off) - z0], -1)
    gv = float(np.hypot(yr - .035 - yb, s2 - s1)) * .75 / wb
    for front in (True, False):
        X = [-1, -.945, -.93, .93, .945, 1]; Tt2 = [0, .04, .06, .92, .945, 1]
        if solid and not front: X = [-1, -.8, -.785, .785, .8, 1]; Tt2 = [0, .30, .32, .80, .82, 1]
        for q in range(5):
            for tq in range(5):
                edge = q in (0, 4) or tq in (0, 4); mat = 'paint' if edge else ('glass_f' if front else 'glass') if (q == 2 and tq == 2) else 'trim'; a, t = np.meshgrid(np.linspace(X[q], X[q + 1], 15 if q == 2 else 3), np.linspace(Tt2[tq], Tt2[tq + 1], 11 if tq == 2 else 3), indexing='ij'); m.grid(mat, cross(front, a, t, .008 if 'glass' in mat else 0), np.stack([a * .75, t * gv], -1), None, front)
                if mat == 'paint': m.grid('liner', cross(front, a, t, .03), None, None, not front)
    for front in (True, False):  # cowl: closes the step between the bonnet or boot lid and the foot of the glass
        a = np.linspace(-1, 1, 25); low = min(c['hood'] if front else c['deck'], yb) - .07; o = -1 if front else 1; T0 = cross(front, a, np.full(25, .01)); B0 = T0 * [1, 0, 1] + [0, low, o * .035]; T1 = T0 + [0, 0, o * .004]
        for flip in (True, False): m.grid('trim' if front else 'paint', np.stack([B0, T1], 1), None, None, flip)
    a, v = np.meshgrid(np.linspace(-1, 1, 25), np.linspace(0, 1, 18), indexing='ij'); F = cross(True, a[:, 0], np.ones(25)); K = cross(False, a[:, 0], np.ones(25)); roof = F[:, None] * (1 - v[..., None]) + K[:, None] * v[..., None]; roof[..., 1] += .030 * np.sin(np.pi * v) * (1 - a**4); m.grid('paint', roof, None, None, True); m.grid('liner', roof - [0, .035, 0])
    for sx in (1, -1): zz = np.linspace(s2 + .05, s3 - .05, 14); m.tube('trim' if c['trim'] != 'chrome' else 'chrome', np.stack([np.full(14, sx * (wr + .004)), np.full(14, yr - .032), zz - z0], -1), .009, 6)
    if solid:  # roof ribs of the van
        for zz in np.linspace(s2 + .3, s3 - .3, 8): m.tube('paint', [[x, yr + .022 * (1 - (x / wr)**4) + .004, zz - z0] for x in np.linspace(-wr + .08, wr - .08, 9)], .012, 6)
    # bumpers wrap round the corners
    tm = {'chrome': 'chrome', 'dark': 'paint', 'black': 'trim'}[c['trim']]; by = c['rock'] + .19
    for e in (0, 1):
        if truck and e: continue
        x = np.linspace(-1, 1, 41); px = np.sign(x) * np.abs(x)**.8 * (hw + .015); dz = np.where(np.abs(x) > .86, ((np.abs(x) - .86) / .14)**2 * .30, 0) + .03 * x * x; z = (-.055 + dz) if not e else (L + .055 - dz); prof = [(-.0, -.085), (.045, -.08), (.062, -.05), (.066, 0), (.062, .045), (.04, .078), (-.0, .085), (-.05, .085)]; Q = np.zeros((41, len(prof), 3)); sg = -1 if not e else 1
        for j, (o, h) in enumerate(prof): Q[:, j] = np.stack([px, np.full(41, by + h), z - z0 + sg * o * (1 - .6 * np.clip((np.abs(x) - .86) / .14, 0, 1))], -1)
        m.grid(tm, Q, None, None, not e); m.tube('trim', np.stack([px * 1.004, np.full(41, by + .005), z - z0 + sg * .068 * (1 - .55 * np.clip((np.abs(x) - .86) / .14, 0, 1))], -1), .022, 8)
        for sx in (1, -1): m.rbox('trim', (sx * hw * .42, by, (z.min() if not e else z.max()) - z0 + sg * .07), (.07, .19, .06), .02)
    # front end
    ny = c['nose']; gy = (by + .11 + ny - .05) / 2; gh = ny - .06 - by - .11; zf = -z0; lamps = dict(head=[], tail=[], turn=[])
    lm, gr = c['lamps'], c.get('grille', 'egg'); gw = hw * dict(quad=.62, slim=.5, wide=.52, round4=.46, round2=.60, popup=.42)[lm]; g2 = gh
    if gr == 'tall': g2 = gh + .06; gw = hw * .36
    gc = gy + (g2 - gh) / 2
    if gr == 'slot': m.rbox('trim', (0, gy - gh * .28, zf - .002), (hw * 1.1, gh * .34, .03), .01)
    elif gr == 'twin':  # two narrow openings in the middle of a black panel
        m.rbox('trim', (0, gy, zf - .002), (gw * 2, gh, .03), .01)
        for sx in (1, -1):
            m.rbox('chrome', (sx * .075, gy, zf - .016), (.125, gh * 1.02, .03), .022); m.rbox('trim', (sx * .075, gy, zf - .026), (.095, gh * .86, .022), .014)
            for x in np.linspace(-.034, .034, 5): m.rbox('chrome', (sx * .075 + x, gy, zf - .036), (.005, gh * .82, .008), .002, k=2)
            for y in np.linspace(gy - gh * .4, gy + gh * .4, 7): m.rbox('trim', (sx * (gw + .15) / 2 + sx * .01, y, zf - .018), (gw - .16, .008, .02), .003, k=2)
    else:
        m.rbox('trim', (0, gc, zf - .002), (gw * 2, g2, .03), .01); m.rbox('chrome', (0, gc + g2 / 2 + .004, zf - .014), (gw * 2 + .03, .018 if gr != 'tall' else .034, .035), .007); m.rbox('chrome', (0, gc - g2 / 2 - .004, zf - .014), (gw * 2 + .03, .014, .035), .006)
        if gr in ('egg', 'tall'):
            for x in np.linspace(-gw + .03, gw - .03, 27 if gr == 'egg' else 21): m.rbox('chrome', (x, gc, zf - .016), (.007, g2 * .96, .018), .003, k=2)
        for y in np.linspace(gc - g2 / 2 + .03, gc + g2 / 2 - .03, 3 if gr != 'bars' else 6): m.rbox('chrome', (0, y, zf - .012), (gw * 2 - .02, .006 if gr != 'bars' else .011, .02), .002, k=2)
        if gr == 'tall':
            for sx in (1, -1): m.rbox('chrome', (sx * (gw + .008), gc, zf - .016), (.026, g2 + .03, .04), .008)
        m.rbox('chrome', (0, gc, zf - .03), (.075, gh * .6, .015) if gr == 'egg' else (.05, .05, .015), .007)
    lw = (hw * .955 - gw - .03); nl = 2 if lm in ('quad', 'round4') else 1; lh = gh * (.92 if nl == 2 or lm == 'wide' else .7)
    for sx in (1, -1):
        for q in range(nl):
            x = sx * (gw + .03 + lw * (q + .5) / nl * .86)
            if lm.startswith('round'):
                r = min(gh * .46, lw / nl * .43) * (1 if q or nl == 1 else .88); m.disc('trim', (x, gy, zf + .004), r * 1.22, .010); m.disc('chrome', (x, gy, zf - .004), r * 1.10, .012); m.disc('reflector', (x, gy, zf - .008), r * .96, .012); m.disc('lamp_head', (x, gy, zf - .013), r * .94, .022)
            elif lm == 'popup': m.rbox('trim', (x, gy, zf + .004), (lw * .84, gh * .42, .04), .01); m.rbox('lamp_head', (x, gy, zf - .012), (lw * .78, gh * .34, .022), .009); m.rbox('trim', (x, c['nose'] + .045, zf + .33), (lw * .80, .006, .24), .002)
            else: m.rbox('chrome', (x, gy, zf + .004), (lw / nl * .84, lh, .04), .012); m.rbox('reflector', (x, gy, zf - .012), (lw / nl * .74, lh * .84, .02), .01); m.rbox('lamp_head', (x, gy, zf - .022), (lw / nl * .74, lh * .84, .02), .009)
            lamps['head'].append([x, gy, zf - .03])
        x = sx * (gw + .03 + lw * .94); m.rbox('lamp_turn', (x, gy, zf + .035), (lw * .13, lh, .07), .015); lamps['turn'].append([x, gy, zf])
    # tail
    if not truck:
        ty = (by + .11 + c['tail'] - .06) / 2; th = c['tail'] - .07 - by - .11; zt = L - z0; tl = c.get('tails', 'block'); tw = hw * (.14 if solid or tl == 'tall' else .62 if tl == 'full' else .40); tx = hw * .93 - tw / 2
        for sx in (1, -1):
            m.rbox('trim', (sx * tx, ty, zt - .004), (tw + .02, th * .9, .03), .012); m.rbox('lamp_tail', (sx * (tx + tw * .14), ty, zt + .008), (tw * .68, th * .80, .028), .012); m.rbox('lamp_rev', (sx * (tx - tw * .35), ty, zt + .008), (tw * .26, th * .80, .028), .010); lamps['tail'].append([sx * tx, ty, zt + .03])
            for q in np.linspace(-.3, .3, 4): m.rbox('trim', (sx * (tx + tw * .14), ty + q * th, zt + .022), (tw * .68, .005, .006), .002, k=2)
        m.rbox('trim', (0, ty, zt - .002), (hw * 2 * .93 - tw * 2 - .05, th * .72, .02), .008); m.rbox('chrome', (0, ty + th * .43, zt + .004), (hw * 1.8, .013, .022), .005); py, pz = ty - th * .02, zt + .016
    else: py, pz = .62, L - z0 + .02
    for e in ((0, by + .015, -z0 - .128), (1, py, pz)):
        s_ = 1 if e[0] else -1; P = np.array([[[-.155, -.078, 0], [-.155, .078, 0]], [[.155, -.078, 0], [.155, .078, 0]]]) * [s_, 1, 1] + [0, e[1], e[2]]; m.grid('plate', P, np.array([[[0, 1.], [0, 0]], [[1, 1], [1, 0]]]), None, False, np.tile([0, 0, float(s_)], (2, 2, 1)))
    # side mouldings, handles, mirrors, exhaust
    for sx in (1, -1):
        sel = [s for s in np.linspace(.35, (L if not truck else s4) - .35, 70) if all(abs(s - ax) > Ra + .04 for ax in c['ax'])]; run = []
        ym = c['rock'] + (yb - c['rock']) * .40
        for j, s in enumerate(sel):
            run.append([sx * (float(width(np.array(s))) + .003), ym, s - z0])
            if j == len(sel) - 1 or sel[j + 1] - s > .12:
                if len(run) > 2: m.tube('trim', run, .016, 8); m.tube('chrome' if c['trim'] == 'chrome' else 'trim', np.array(run) + [sx * .010, .014, 0], .006, 6)
                run = []
        for d in c['doors'][1:]: hx = float(width(np.array(d))) - .012; m.rbox('chrome' if c['trim'] != 'black' else 'trim', (sx * hx, yb - .13, d - .16 - z0), (.035, .026, .15), .01); m.rbox('trim', (sx * (hx - .008), yb - .13, d - .16 - z0), (.03, .05, .17), .012)
        mz = s1 + .30 - z0; m.rbox('paint' if c['trim'] != 'chrome' else 'chrome', (sx * (hw + .07), yb + .10, mz), (.17, .115, .075), .03); m.rbox('mirror', (sx * (hw + .07), yb + .10, mz + .036), (.145, .092, .008), .003); m.rbox('trim', (sx * (hw - .04), yb + .055, mz), (.10, .035, .05), .012)
    m.tube('chrome', [[-hw * .55, c['rock'] + .02, L - z0 - .5], [-hw * .55, c['rock'] + .015, L - z0 + .03]], .027, 12); m.tube('trim', [[hw * .72, yb - .01, s1 - z0 - .25], [hw * .735, yb + .8, s1 - z0 - .05]], .0025, 5)
    # interior
    fl = c['rock'] + .10; m.rbox('carpet', (0, fl - .02, (s1 + s4) / 2 - z0), (hw * 1.8, .04, s4 - s1 + .4), .01)
    iw = wb - .06; se = .98 if not cabt and not solid else yb - .05; sy = fl + .23; sz = (s1 + .98 if not solid else s1 + .92) + (.08 if cabt else 0)
    seats = [sz + .02] + ([sz + min(1.0, s4 - sz - .50)] if (s4 - sz) > 1.25 and not solid else [])
    def corners(ce, size, rot): return (np.array([[a, b, d] for a in (-.5, .5) for b in (-.5, .5) for d in (-.5, .5)]) * size) @ rx(rot).T + ce
    def inside(P):  # every corner clear of the roof lining, the side glass and the sloping front and rear glass
        t = np.clip((P[:, 1] - yb) / (yr - .035 - yb), 0, 1); lim = np.where(P[:, 1] < yb, iw, wb + (wr - wb) * t**1.12) - .02; S_ = P[:, 2] + z0
        return bool(np.all(P[:, 1] < yr - .075) and np.all(np.abs(P[:, 0]) < lim) and np.all(S_ < s4 + (s3 - s4) * t - .035) and np.all(S_ > s1 + (s2 - s1) * t + .035))
    for q, z in enumerate(seats):  # same seat in every car, lowered, slimmed or moved forward only as far as the glass demands
        best = None
        for hb in np.arange(.60, .33, -.02):
            for wd in np.arange(.90, .61, -.04):
                for fw in np.arange(0, .17, .02):
                    for head in ((True, False) if not cabt else (False,)):
                        cx = iw * .49 - (.90 - wd) * iw * .25; ba = ((cx, sy + .04 + hb / 2, z - fw + .229 + .238 * hb / 2 - z0), (iw * wd, hb, .17)); hr = ((cx, sy + .12 + hb, z - fw + .238 + .238 * (hb + .08) - z0), (.27, .17, .10))
                        if inside(corners(*ba, .24)) and (not head or inside(corners(*hr, .2))):
                            cost = (.60 - hb) + (.90 - wd) * .5 + fw * 1.2 + (0 if head or cabt else .12 if q else .5)
                            if best is None or cost < best[0]: best = (cost, hb, wd, fw, head, ba, hr)
        assert best or q, f'{name}: no seat fits row {q}'
        if not best: continue
        _, hb, wd, fw, head, ba, hr = best; print(f'  {name} row {q}: back {hb:.2f} m, width {wd:.2f}, forward {fw:.2f}, headrest {head}')
        kx = min(1., (hw - .37) / (iw * .95)) if q else 1.  # the back bench stays between the wheel arches
        for sx in (1, -1):
            mir = np.array([sx * kx, 1, 1]); m.rbox('seat', (sx * iw * .49 * kx, sy, z - fw - z0), (iw * .92 * kx, .17, .54), .07, k=5); m.rbox('seat', tuple(np.array(ba[0]) * mir), (ba[1][0] * kx, ba[1][1], ba[1][2]), .07, rx(.24), 5)
            if head: m.rbox('seat', tuple(np.array(hr[0]) * mir), hr[1], .045, rx(.2), 4)
    for sx in (1, -1):
        zz = np.linspace(s1 + .02, s4 - .03, 20); D = np.stack([np.stack([np.full(20, sx * (iw + .03 - .03 * np.sin(np.pi * h))), np.full(20, fl + (yb - .01 - fl) * h), zz - z0], -1) for h in np.linspace(0, 1, 9)], 0); m.grid('door', D, None, None, sx > 0)
        m.rbox('dash', (sx * (iw - .04), yb - .20, s1 + .95 - z0), (.09, .05, .42), .02); m.rbox('dash', (sx * (iw + .055), yb - .005, (s1 + s4) / 2 - z0), (.07, .03, s4 - s1 - .1), .012); m.rbox('chrome', (sx * (iw - .01), yb - .10, s1 + .72 - z0), (.02, .02, .10), .008)
    dz = s1 + .30 - z0; dy = yb - .035  # dashboard: lofted padded top, vertical fascia, knee roll
    prof = np.array([(-.34, .000), (-.20, .018), (-.05, .024), (.03, .018), (.066, -.004), (.075, -.03), (.060, -.055), (.050, -.09), (.052, -.19), (.070, -.205), (.075, -.23), (.05, -.29), (-.05, -.36)]); xs = np.linspace(-iw - .01, iw + .01, 60); Q = np.zeros((60, len(prof), 3)); drv = -iw * .49
    for i, x in enumerate(xs):
        hump = np.exp(-((x - drv) / .235)**6); Q[i, :, 0] = x; Q[i, :, 1] = dy + prof[:, 1] + hump * np.interp(np.arange(len(prof)), [0, 1, 3, 5, 6, 8], [0, .015, .062, .058, .03, 0]); Q[i, :, 2] = dz + prof[:, 0] - .035 * (1 - (x / iw)**2) * 0 + hump * np.interp(np.arange(len(prof)), [0, 2, 4, 5, 6, 7], [0, .02, .055, .05, .008, 0])
    m.grid('dash', Q, np.stack(np.meshgrid(xs, np.arange(len(prof)) * .05, indexing='ij'), -1), None, True)
    q = np.array([[[drv - .185, -.083, .0565], [drv - .185, .025, .066]], [[drv + .185, -.083, .0565], [drv + .185, .025, .066]]]) + [0, dy, dz]; m.grid('gauges', q, np.array([[[0, 1.], [0, 0]], [[1, 1], [1, 0]]]), None, False, np.tile([0, .1, 1.], (2, 2, 1)))
    m.rbox('trim', (.02, dy - .135, dz + .052), (.21, .062, .02), .006); q = np.array([[[-.075, -.158, .0635], [-.075, -.112, .0635]], [[.115, -.158, .0635], [.115, -.112, .0635]]]) + [0, dy, dz]; m.grid('radio', q, np.array([[[0, 1.], [0, 0]], [[1, 1], [1, 0]]]), None, False, np.tile([0, 0, 1.], (2, 2, 1)))
    for x in (drv - .245, .02 - .06, .02 + .06, iw * .9):
        m.rbox('trim', (x, dy - .065, dz + .056), (.105, .048, .02), .006)
        for h in np.linspace(-.015, .015, 4): m.rbox('dash', (x, dy - .065 + h, dz + .067), (.095, .004, .008), .0015, k=2)
    m.rbox('wood', (iw * .55, dy - .15, dz + .053), (iw * .70, .055, .008), .003); m.rbox('chrome', (iw * .55, dy - .178, dz + .055), (iw * .72, .005, .008), .002, k=2)
    for x in (-.052, .092): m.lathe('chrome', [(0, .011), (.018, .010), (.020, .008), (.020, 0)], 16, (0, 0, 0)) if False else m.rbox('chrome', (x, dy - .135, dz + .072), (.018, .018, .02), .008)
    m.rbox('trim', (0, yr - .135, s2 + .02 - z0), (.23, .062, .03), .014, rx(.15)); m.rbox('mirror', (0, yr - .135, s2 + .037 - z0), (.212, .046, .004), .001, rx(.15), 2)
    for sx in (1, -1): m.rbox('liner', (sx * wr * .52, yr - .068, s2 + .10 - z0), (wr * .80, .014, .16), .006, rx(-.12))
    m.tube('dash', [[drv, dy - .11, dz + .02], [drv, dy - .045, dz + .185]], .030, 14); m.tube('trim', [[drv + .02, dy - .055, dz + .13], [drv + .14, dy - .02, dz + .13]], .006, 8); m.tube('trim', [[drv - .02, dy - .055, dz + .13], [drv - .13, dy - .03, dz + .13]], .005, 8)
    # steering wheel, rotates about its local Z
    w = Mesh(); a = np.linspace(0, 2 * np.pi, 56, endpoint=False); w.tube('wheelrim', np.stack([.192 * np.cos(a), .192 * np.sin(a), 0 * a], -1), .0145, 12, True)
    for g in (np.radians(-8), np.radians(188), np.radians(270)): w.rbox('wheelrim', (np.cos(g) * .105, np.sin(g) * .105, -.012), (.16 if abs(np.sin(g)) < .5 else .034, .034 if abs(np.sin(g)) < .5 else .16, .018), .008)
    w.rbox('wheelrim', (0, -.004, -.008), (.135, .105, .05), .022, k=5); w.rbox('chrome', (0, 0, .0185), (.03, .022, .004), .0015)
    st = [drv, dy - .038, dz + .205]
    if truck:
        fz = L - z0; M = Mesh(); m.rbox('paint', (0, .93, (s4 + 5.9) / 2 - z0 + .08), (hw * 1.98, .16, 5.9 - s4 + .05), .02); m.rbox('grate', (0, 1.015, (s4 + 5.9) / 2 - z0 + .08), (hw * 1.9, .02, 5.9 - s4 - .02), .004)
        for sx in (1, -1):
            a = np.linspace(-.12, np.pi + .12, 22); cz, cy = c['ax'][1] - z0, R + .02; F = np.stack([np.stack([np.full(22, sx * x), cy + (Ra + .05) * np.sin(a), cz + (Ra + .05) * np.cos(a)], -1) for x in (hw + .10, hw + .10, hw - .32)], 0); F[0, :, 1:] = (F[0, :, 1:] - [cy, cz]) * .93 + [cy, cz]; m.grid('paint', F, None, None, sx > 0)
            m.rbox('paint', (sx * (hw - .10), 1.17, s4 + .55 - z0), (.18, .32, .85), .02); m.rbox('chrome', (sx * (hw - .005), 1.17, s4 + .55 - z0), (.012, .035, .16), .006); m.rbox('trim', (sx * hw * .42, .60, (s4 + L) / 2 - z0), (.12, .20, L - s4 - .1), .02)
            m.rbox('trim', (sx * hw * .8, .84, fz - .56), (.30, .14, .06), .015); m.rbox('lamp_tail', (sx * hw * .84, .84, fz - .52), (.18, .10, .03), .01); lamps['tail'].append([sx * hw * .84, .84, fz - .49]); m.rbox('lamp_rev', (sx * hw * .66, .84, fz - .52), (.08, .10, .03), .01)
            m.tube('steel', [[sx * .42, 1.0, s4 + .95 - z0], [sx * .30, 1.75, s4 + 1.25 - z0], [sx * .06, 2.42, fz - .55]], .055, 12); m.tube('steel', [[sx * .42, 1.0, s4 + 2.1 - z0], [sx * .22, 1.95, s4 + 1.65 - z0]], .045, 10)
        m.tube('steel', [[-.48, 1.0, s4 + .9 - z0], [.48, 1.0, s4 + .9 - z0]], .05, 10); m.rbox('steel', (0, 1.16, s4 + 1.0 - z0), (.5, .28, .34), .03); m.lathe('steel', [(-.2, .02), (-.2, .15), (-.18, .15), (-.18, .10), (.18, .10), (.18, .15), (.2, .15), (.2, .02)], 24, (0, 1.36, s4 + 1.0 - z0)); m.tube('steel', [[0, 1.45, s4 + 1.02 - z0], [0, 2.50, fz - .57]], .010, 6); m.tube('steel', [[0, 2.48, fz - .5], [0, 1.28, fz - .46]], .010, 6)
        m.lathe('chrome', [(-.03, .02), (-.03, .07), (-.02, .055), (.02, .055), (.03, .07), (.03, .02)], 20, (0, 2.44, fz - .54)); a = np.linspace(-.6, 3.9, 16); m.tube('steel', np.stack([.055 * np.cos(a), 1.16 + .055 * np.sin(a), np.full(16, fz - .46)], -1), .015, 8); m.tube('steel', [[0, 1.30, fz - .46], [0, 1.21, fz - .46]], .02, 8)
        m.rbox('steel', (0, .72, fz - .38), (.16, .12, .75), .02); m.rbox('steel', (0, .60, fz - .04), (1.5, .11, .11), .02); m.tube('chrome', [[hw * .9, .8, s4 + .10 - z0], [hw * .9, 2.45, s4 + .10 - z0]], .05, 12); m.tube('chrome', [[-hw * .9, .8, s4 + .10 - z0], [-hw * .9, 2.45, s4 + .10 - z0]], .05, 12)
        m.rbox('trim', (0, yr + .035, (s2 + s3) / 2 - z0), (1.30, .05, .20), .015)
        for sx in (1, -1): m.rbox('beacon', (sx * .48, yr + .115, (s2 + s3) / 2 - z0), (.26, .12, .17), .04, k=5)
        for sx in (-.3, 0, .3): m.rbox('lamp_turn', (sx, yr + .02, s2 + .03 - z0), (.07, .035, .05), .012)
    # wheel
    t = Mesh(); hwid = .105 if not truck else .13; rr = R * .63
    t.lathe('tire', [(-hwid + .02, rr), (-hwid, rr + .02), (-hwid - .004, (R + rr) / 2), (-hwid + .008, R - .022), (-hwid + .028, R - .003), (-hwid * .5, R), (0, R + .001), (hwid * .5, R), (hwid - .028, R - .003), (hwid - .008, R - .022), (hwid + .004, (R + rr) / 2), (hwid, rr + .02), (hwid - .02, rr)], 48, flip=True)
    cap = [(hwid - .02, rr), (hwid - .004, rr - .004), (hwid - .012, rr - .022), (hwid - .045, rr - .034), (hwid - .055, rr * .72), (hwid - .030, rr * .50), (hwid - .018, rr * .34), (hwid - .012, rr * .30), (hwid - .004, rr * .16), (hwid - .002, 0)]; t.lathe('rim', cap, 48, flip=True); t.lathe('under', [(hwid - .05, rr), (-hwid + .02, rr), (-hwid + .03, 0)], 32, flip=True); t.lathe('under', [(-hwid + .025, rr), (-hwid + .025, 0)], 32, flip=True)
    hub = c.get('hubs', 'slot')
    ring = lambda n: [q / n * 2 * np.pi for q in range(n)]
    if hub in ('slot', 'steel'):
        for g in ring(10 if hub == 'slot' else 8): t.rbox('under', (hwid - .048, np.cos(g) * rr * .76, np.sin(g) * rr * .76), (.012, .034, .05), .008, rx(g))
    elif hub == 'cover':  # full plastic cover with radial fins
        for g in ring(28): t.rbox('rim', (hwid - .030, np.cos(g) * rr * .68, np.sin(g) * rr * .68), (.022, rr * .44, .010), .004, rx(g), 2)
        t.lathe('chrome', [(hwid - .02, rr * .36), (hwid - .002, rr * .33), (hwid + .002, .001)], 32, flip=True)
    elif hub == 'wire':
        for g in ring(36): t.rbox('chrome', (hwid - .026, np.cos(g) * rr * .62, np.sin(g) * rr * .62), (.007, rr * .60, .006), .002, rx(g + .22), 2); t.rbox('chrome', (hwid - .034, np.cos(g) * rr * .62, np.sin(g) * rr * .62), (.007, rr * .60, .006), .002, rx(g - .22), 2)
        t.lathe('chrome', [(hwid - .03, rr * .30), (hwid + .004, rr * .24), (hwid + .010, .001)], 32, flip=True)
    elif hub == 'mesh':
        for g in ring(16): t.rbox('rim', (hwid - .024, np.cos(g) * rr * .62, np.sin(g) * rr * .62), (.016, rr * .66, .013), .004, rx(g + .30), 2); t.rbox('rim', (hwid - .028, np.cos(g) * rr * .62, np.sin(g) * rr * .62), (.016, rr * .66, .013), .004, rx(g - .30), 2)
        t.lathe('trim', [(hwid - .054, rr * .95), (hwid - .054, rr * .3)], 32, flip=True)
    elif hub == 'star':
        for g in ring(5): t.rbox('rim', (hwid - .026, np.cos(g) * rr * .58, np.sin(g) * rr * .58), (.030, rr * .78, .060), .012, rx(g), 4)
        t.lathe('trim', [(hwid - .050, rr * .95), (hwid - .050, rr * .3)], 32, flip=True)
    if hub not in ('wire', 'cover'):
        for q in range(5): g = q / 5 * 2 * np.pi; t.rbox('chrome', (hwid - .010, np.cos(g) * rr * .23, np.sin(g) * rr * .23), (.014, .017, .017), .005)
    tris = write_glb(f'{OUT}/{name}.glb', [('body', m, (0, 0, 0)), ('steering', w, st), ('wheel', t, (0, 0, 0))])
    print(name, tris, 'tris'); return dict(length=L, half_width=hw, height=yr, belt=yb, rock=c['rock'], wheel_radius=R, axles=[a - z0 for a in c['ax']], track=hw - hwid - .035, doors=[d - z0 for d in c['doors']], hood=[s1 - z0], deck=[s4 - z0], roof=[s2 - z0, s3 - z0], steering=st, driver=[drv, sy + .02, sz - z0], passenger=[-drv, sy + .02, sz - z0], lamps=lamps, windshield=[s1 - z0, yb, s2 - z0, yr], glass_v=gv, glass_half=[wb, wr], wheel_half_width=hwid)
json.dump({k: build(k, v) for k, v in CARS.items()}, open(f'{OUT}/cars.json', 'w'), indent=1)

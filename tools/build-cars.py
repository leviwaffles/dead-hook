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
            f = lambda A: np.concatenate(A) @ np.array([[0, 0, -1.], [0, 1, 0], [1, 0, 0]]); s.add(q, f(P) + np.array(c), -f(N), np.concatenate(U), np.concatenate(I))
    def tube(s, mat, path, r, seg=10, closed=False, mouth=False):
        """Round bar with rounded bends and closed ends. mouth: the last end is an open pipe you can look into."""
        P = np.asarray(path, float)
        if not closed and len(P) > 2:  # round off sharp bends
            Q = [P[0]]
            for i in range(1, len(P) - 1):
                a, b = P[i] - P[i - 1], P[i + 1] - P[i]; la, lb = np.linalg.norm(a), np.linalg.norm(b)
                if a @ b < .93 * la * lb: k = min(3 * r, .42 * la, .42 * lb); p0, p1 = P[i] - a / la * k, P[i] + b / lb * k; Q += [(1 - t)**2 * p0 + 2 * t * (1 - t) * P[i] + t * t * p1 for t in np.linspace(0, 1, 6)]
                else: Q.append(P[i])
            P = np.array(Q + [P[-1]])
        if closed: T = np.roll(P, -1, 0) - np.roll(P, 1, 0)
        else: T = np.empty_like(P); T[1:-1] = P[2:] - P[:-2]; T[0] = P[1] - P[0]; T[-1] = P[-1] - P[-2]
        T /= np.linalg.norm(T, axis=1, keepdims=True)
        if closed: P = np.vstack([P, P[:1]]); T = np.vstack([T, T[:1]])
        A = np.empty_like(P); a = np.cross(T[0], [0, 1., 0] if abs(T[0, 1]) < .9 else [1., 0, 0])
        for i in range(len(P)): a = a - T[i] * (a @ T[i]); a = a / np.linalg.norm(a); A[i] = a  # carried along the path, so it never flips
        if not closed:
            ring = lambda i, q: np.cos(e_)[:, None] * A[i] * q + np.sin(e_)[:, None] * np.cross(A[i], T[i]) * q; e_ = np.linspace(0, 2 * np.pi, seg + 1)
            for i, sg in ((0, -1.), (len(P) - 1, 1.)):
                n = T[i] * sg; flat = lambda G: np.broadcast_to(n, G.shape)
                if mouth and i: G = np.stack([P[i] + ring(i, r), P[i] + ring(i, r * .82)]); s.grid(mat, G, None, None, False, flat(G)); H = np.stack([P[i] + ring(i, r * .82), P[i] - T[i] * r * 4 + ring(i, r * .82)]); s.grid('under', H, None, None, False, np.stack([-ring(i, 1.)] * 2)); G = np.stack([P[i] - T[i] * r * 4 + ring(i, r * .82), P[i] - T[i] * r * 4 + ring(i, 1e-5)]); s.grid('under', G, None, None, False, flat(G))
                else: G = np.stack([P[i] + ring(i, r), P[i] + ring(i, 1e-5)]); s.grid(mat, G, None, None, False, flat(G))
        B = np.cross(A, T); a = np.linspace(0, 2 * np.pi, seg + 1); N = np.cos(a)[None, :, None] * A[:, None] + np.sin(a)[None, :, None] * B[:, None]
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
    # ---- full-size and family cars
    sedan=dict(L=5.38, hw=.965, yr=1.42, belt=.94, hood=.90, nose=.80, deck=.94, tail=.88, rock=.23, ax=(1.00, 3.95), s=(1.72, 2.36, 3.70, 4.22), wr=.71, R=.345, doors=(1.80, 2.82, 3.78), pill=(.46,), trim='chrome', lamps='quad', hubs='steel', hip=.008, waist=0., bow=.06, rake=.05, trake=.08, arc=.035, peak=.018),
    yacht=dict(L=5.85, hw=1.01, yr=1.40, belt=.93, hood=.93, nose=.84, deck=.94, tail=.86, rock=.24, ax=(1.02, 4.20), s=(2.02, 2.68, 3.92, 4.36), wr=.74, R=.350, doors=(2.10, 3.10, 4.02), pill=(.48,), trim='chrome', lamps='stack', grille='tall', tails='tall', hubs='cover', bumper='big', ex=('whitewall', 'ornament', 'vinyl'), bow=.10, rake=-.05, trake=-.04, peak=.034, tpeak=.030, bulge=.026, kick=.018, hip=.016),
    luxury=dict(L=5.62, hw=.97, yr=1.42, belt=.95, hood=.93, nose=.85, deck=.96, tail=.90, rock=.23, ax=(1.00, 4.06), s=(1.98, 2.54, 3.92, 4.28), wr=.73, R=.345, doors=(2.06, 3.04, 3.96), pill=(.48,), trim='chrome', lamps='wide', grille='tall', tails='tall', hubs='wire', ex=('whitewall', 'ornament', 'vinyl'), bow=.04, rake=.02, trake=-.03, peak=.026, tpeak=.024),
    limo=dict(L=7.10, hw=.97, yr=1.45, belt=.95, hood=.93, nose=.85, deck=.96, tail=.90, rock=.23, ax=(1.00, 5.54), s=(1.98, 2.54, 5.40, 5.76), wr=.73, R=.345, doors=(2.06, 3.04, 4.50, 5.42), pill=(.28, .62), trim='chrome', lamps='wide', grille='tall', tails='tall', hubs='wire', ex=('whitewall', 'ornament', 'antenna', 'vinyl'), bow=.04, rake=.02, trake=-.03, peak=.026, tpeak=.024, arc=.02),
    hearse=dict(L=6.10, hw=.98, yr=1.58, belt=.96, hood=.93, nose=.85, deck=.96, tail=.94, rock=.24, ax=(1.00, 4.54), s=(1.98, 2.56, 5.62, 5.96), wr=.76, R=.350, doors=(2.06, 3.04), pill=(.30,), trim='chrome', lamps='wide', grille='tall', tails='tall', hubs='cover', panel=True, ex=('whitewall', 'vinyl', 'ornament'), bow=.04, rake=.02, arc=.03),
    interceptor=dict(L=5.38, hw=.965, yr=1.41, belt=.94, hood=.90, nose=.79, deck=.94, tail=.88, rock=.21, ax=(1.00, 3.95), s=(1.72, 2.36, 3.70, 4.22), wr=.71, R=.350, doors=(1.80, 2.82, 3.78), pill=(.46,), trim='dark', lamps='aero', grille='bars', hubs='steel', bumper='soft', ex=('antenna', 'bull'), hip=.010, waist=0., bow=.09, rake=.12, trake=.10, arc=.045, rc=.12),
    midsize=dict(L=4.82, hw=.90, yr=1.39, belt=.89, hood=.86, nose=.70, deck=.94, tail=.86, rock=.20, ax=(.98, 3.64), s=(1.42, 2.22, 3.42, 4.12), wr=.63, R=.320, doors=(1.62, 2.58, 3.50), pill=(.47,), trim='dark', lamps='aero', grille='slot', tails='full', hubs='cover', bumper='soft', rc=.17, bow=.17, rake=.24, tbow=.12, trake=.12, tap=.07, ttap=.06, arc=.065, wedge=.04, hip=.016, peak=.006),
    compact=dict(L=4.28, hw=.83, yr=1.38, belt=.89, hood=.86, nose=.75, deck=.92, tail=.87, rock=.21, ax=(.84, 3.30), s=(1.28, 1.88, 3.10, 3.56), wr=.62, R=.292, doors=(1.42, 2.26, 3.02), pill=(.47,), trim='black', lamps='wide', grille='bars', tails='block', hubs='steel', bow=.06, rake=.10, arc=.035),
    econo=dict(L=4.02, hw=.80, yr=1.37, belt=.88, hood=.85, nose=.70, deck=.90, tail=.86, rock=.20, ax=(.78, 3.16), s=(1.12, 1.80, 2.90, 3.36), wr=.60, R=.280, doors=(1.28, 2.10, 2.86), pill=(.48,), trim='black', lamps='wide', grille='slot', tails='block', hubs='steel', bumper='soft', rc=.11, bow=.09, rake=.18, tap=.05, arc=.05, wedge=.03),
    # ---- small ones
    mini=dict(L=3.42, hw=.75, yr=1.40, belt=.88, hood=.84, nose=.73, deck=.90, tail=.88, rock=.20, ax=(.66, 2.86), s=(.92, 1.50, 2.98, 3.32), wr=.58, R=.262, doors=(1.04, 2.06), pill=(.54,), trim='black', lamps='round2', grille='bars', tails='tall', hubs='steel', bow=.10, rake=.10, rc=.12, tap=.06, arc=.05, tyre=.085),
    hatch=dict(L=3.98, hw=.82, yr=1.38, belt=.88, hood=.85, nose=.72, deck=.92, tail=.89, rock=.20, ax=(.80, 3.22), s=(1.18, 1.84, 3.30, 3.84), wr=.61, R=.288, doors=(1.34, 2.50), pill=(.56,), trim='black', lamps='quad', bow=.06, rake=.10, arc=.045, wedge=.03),
    hothatch=dict(L=3.96, hw=.86, yr=1.35, belt=.87, hood=.85, nose=.72, deck=.92, tail=.89, rock=.15, ax=(.78, 3.24), s=(1.18, 1.84, 3.30, 3.84), wr=.61, R=.305, doors=(1.34, 2.50), pill=(.56,), trim='dark', lamps='round4', grille='bars', tails='block', hubs='mesh', bumper='soft', ex=('flares', 'skirts', 'fogs', 'lip'), bow=.09, rake=.12, arc=.045, wedge=.035, hip=.03, rimk=.70),
    euro=dict(L=4.52, hw=.86, yr=1.38, belt=.90, hood=.87, nose=.76, deck=.93, tail=.86, rock=.20, ax=(.80, 3.46), s=(1.48, 2.10, 3.28, 3.76), wr=.64, R=.308, doors=(1.60, 2.50, 3.24), pill=(.47,), trim='black', lamps='round4', grille='twin', tails='block', hubs='mesh', bow=.07, rake=-.10, trake=.06, arc=.045, wedge=.025, hip=.012),
    exec=dict(L=5.02, hw=.92, yr=1.44, belt=.94, hood=.91, nose=.80, deck=.95, tail=.88, rock=.21, ax=(.88, 3.82), s=(1.66, 2.36, 3.62, 4.18), wr=.68, R=.330, doors=(1.78, 2.76, 3.64), pill=(.47,), trim='chrome', lamps='wide', grille='tall', tails='block', hubs='slot', bumper='soft', rc=.11, bow=.07, rake=.10, trake=.10, arc=.05, wedge=.03, hip=.014, ex=('ornament',)),
    sportsedan=dict(L=4.52, hw=.89, yr=1.35, belt=.89, hood=.87, nose=.75, deck=.93, tail=.87, rock=.15, ax=(.80, 3.46), s=(1.48, 2.12, 3.28, 3.80), wr=.64, R=.322, doors=(1.60, 2.50, 3.24), pill=(.47,), trim='dark', lamps='round4', grille='twin', tails='block', hubs='mesh', bumper='soft', ex=('wing', 'skirts', 'fogs'), bow=.09, rake=-.04, trake=.06, arc=.045, wedge=.03, hip=.034, peak=.02, rimk=.70, tyre=.115),
    # ---- coupes and fast cars
    coupe=dict(L=5.08, hw=.92, yr=1.34, belt=.90, hood=.88, nose=.76, deck=.93, tail=.86, rock=.20, ax=(1.02, 3.76), s=(1.92, 2.62, 3.40, 4.06), wr=.65, R=.338, doors=(2.02, 3.32), pill=(.62,), trim='dark', lamps='slim', hubs='slot', bow=.10, rake=.18, trake=.10, kick=.022, hip=.022, peak=.024, arc=.035),
    personal=dict(L=5.48, hw=.99, yr=1.35, belt=.93, hood=.92, nose=.83, deck=.95, tail=.88, rock=.23, ax=(1.02, 3.98), s=(2.10, 2.70, 3.48, 3.92), wr=.70, R=.345, doors=(2.18, 3.46), pill=(.66,), trim='chrome', lamps='stack', grille='tall', tails='tall', hubs='wire', ex=('whitewall', 'vinyl', 'ornament'), bow=.06, rake=-.04, trake=-.05, kick=.045, hip=.026, waist=.018, peak=.040, tpeak=.03, bulge=.03),
    pony=dict(L=4.56, hw=.88, yr=1.32, belt=.88, hood=.87, nose=.74, deck=.92, tail=.88, rock=.18, ax=(.92, 3.48), s=(1.72, 2.36, 3.08, 3.92), wr=.62, R=.322, doors=(1.80, 2.98), pill=(.60,), trim='dark', lamps='quad', grille='slot', tails='full', hubs='star', bumper='soft', ex=('scoop', 'lip', 'fogs'), bow=.10, rake=.18, trake=.12, arc=.03, wedge=.03, hip=.018, peak=.02),
    muscle=dict(L=4.92, hw=.96, yr=1.33, belt=.89, hood=.89, nose=.80, deck=.93, tail=.86, rock=.22, ax=(.96, 3.70), s=(1.96, 2.60, 3.34, 4.14), wr=.66, R=.350, doors=(2.04, 3.26), pill=(.66,), trim='chrome', lamps='round2', grille='bars', tails='full', hubs='star', ex=('scoop', 'lip'), bow=.10, rake=-.14, trake=-.10, kick=.060, hip=.038, waist=.024, peak=.030, tpeak=.02, bulge=.035, arc=.035, tyre=.125),
    fastback=dict(L=4.78, hw=.93, yr=1.30, belt=.87, hood=.87, nose=.77, deck=.90, tail=.88, rock=.20, ax=(.90, 3.66), s=(1.92, 2.52, 3.02, 4.62), wr=.64, R=.345, doors=(2.00, 3.20), pill=(.50,), trim='chrome', lamps='round2', grille='egg', tails='block', hubs='slot', ex=('louvre', 'scoop'), bow=.11, rake=-.20, trake=-.12, kick=.050, hip=.034, waist=.022, peak=.026, bulge=.03, arc=.03, tyre=.12),
    turbo=dict(L=4.38, hw=.86, yr=1.27, belt=.85, hood=.83, nose=.66, deck=.90, tail=.86, rock=.16, ax=(.88, 3.34), s=(1.50, 2.24, 2.92, 4.06), wr=.60, R=.312, doors=(1.62, 2.80), pill=(.56,), trim='dark', lamps='popup', grille='slot', tails='full', hubs='mesh', bumper='soft', ex=('vents', 'wing', 'skirts'), rc=.12, bow=.14, rake=.26, trake=.12, tap=.05, arc=.04, wedge=.04, hip=.026, rimk=.68),
    sports=dict(L=4.42, hw=.89, yr=1.24, belt=.82, hood=.80, nose=.62, deck=.88, tail=.86, rock=.16, ax=(.90, 3.34), s=(1.54, 2.32, 2.90, 4.02), wr=.58, R=.318, doors=(1.66, 2.82), pill=(.60,), trim='dark', lamps='popup', grille='slot', tails='full', hubs='star', bumper='soft', rc=.14, bow=.17, rake=.34, trake=.10, tap=.06, ttap=.04, kick=.025, hip=.040, waist=.02, peak=.040, arc=.035, rimk=.68, tyre=.12),
    gt=dict(L=4.70, hw=.93, yr=1.27, belt=.85, hood=.84, nose=.66, deck=.90, tail=.83, rock=.17, ax=(.86, 3.46), s=(1.86, 2.56, 3.06, 4.24), wr=.60, R=.335, doors=(1.96, 3.16), pill=(.58,), trim='dark', lamps='aero', grille='slot', tails='block', hubs='star', bumper='soft', rc=.18, bow=.20, rake=.30, tbow=.14, trake=.16, tap=.08, ttap=.07, kick=.03, hip=.046, waist=.024, peak=.030, bulge=.04, arc=.045, rimk=.70, tyre=.125),
    wedge=dict(L=4.40, hw=.98, yr=1.13, belt=.77, hood=.74, nose=.52, deck=.86, tail=.86, rock=.14, ax=(1.02, 3.56), s=(1.12, 2.12, 2.62, 3.70), wr=.58, R=.322, doors=(1.34, 2.62), pill=(.56,), trim='dark', lamps='popup', grille='slot', tails='full', hubs='star', bumper='soft', ex=('louvre', 'skirts', 'wing'), rc=.15, bow=.18, rake=.55, tbow=.03, trake=-.06, tap=.09, ttap=0., kick=.05, hip=.050, waist=.02, wedge=.05, peak=.03, arc=.025, rimk=.70, tyre=.14),
    roadster=dict(L=3.98, hw=.82, yr=1.24, belt=.81, hood=.80, nose=.64, deck=.85, tail=.78, rock=.17, ax=(.74, 3.04), s=(1.46, 1.98, 2.56, 3.02), wr=.60, R=.295, doors=(1.56, 2.62), pill=(), trim='chrome', lamps='round2', grille='slot', tails='block', hubs='wire', ex=('softtop',), rc=.17, bow=.16, rake=.18, tbow=.10, trake=.10, tap=.09, ttap=.08, kick=.03, hip=.034, waist=.02, peak=.045, tpeak=.03, arc=.035),
    # ---- wagons, vans, 4x4s
    wagon=dict(L=5.50, hw=.98, yr=1.46, belt=.95, hood=.91, nose=.81, deck=.96, tail=.93, rock=.24, ax=(1.00, 3.98), s=(1.76, 2.40, 5.02, 5.38), wr=.73, R=.342, doors=(1.86, 2.88, 3.82), pill=(.30, .60), trim='chrome', lamps='quad', grille='egg', tails='tall', hubs='cover', ex=('rack',), bow=.06, rake=.05, trake=.10, arc=.03, peak=.018, hip=.008),
    eurowagon=dict(L=4.80, hw=.86, yr=1.46, belt=.92, hood=.89, nose=.79, deck=.93, tail=.91, rock=.21, ax=(.86, 3.62), s=(1.58, 2.18, 4.50, 4.72), wr=.68, R=.312, doors=(1.70, 2.58, 3.38), pill=(.31, .60), trim='black', lamps='wide', grille='bars', tails='tall', hubs='slot', bumper='big', ex=('rack',), bow=.04, rake=.04, trake=.03, arc=.02),
    minivan=dict(L=4.50, hw=.90, yr=1.66, belt=1.01, hood=.95, nose=.82, deck=1.02, tail=1.00, rock=.25, ax=(.86, 3.70), s=(1.06, 1.84, 4.24, 4.44), wr=.76, R=.312, doors=(1.24, 2.20, 3.10), pill=(.31, .62), trim='black', lamps='wide', grille='bars', tails='tall', hubs='cover', rc=.11, bow=.09, rake=.16, arc=.03, ex=('rack',)),
    van=dict(L=5.30, hw=.99, yr=2.08, belt=1.18, hood=1.06, nose=.95, deck=1.20, tail=1.18, rock=.33, ax=(.88, 4.10), s=(.92, 1.54, 5.14, 5.26), wr=.86, R=.365, doors=(1.06, 2.08), pill=(.23,), trim='black', lamps='quad', panel=True, bow=.08, rake=.05, arc=.02, hip=.004, waist=0.),
    conversion=dict(L=5.36, hw=.99, yr=2.16, belt=1.16, hood=1.06, nose=.95, deck=1.18, tail=1.16, rock=.28, ax=(.90, 4.12), s=(.92, 1.54, 5.18, 5.30), wr=.86, R=.375, doors=(1.06, 2.08), pill=(.25, .60), trim='chrome', lamps='wide', grille='egg', tails='tall', hubs='star', ex=('skirts', 'steps', 'spare', 'rack'), bow=.08, rake=.05, arc=.05, waist=0., tyre=.125),
    suv=dict(L=4.75, hw=.93, yr=1.76, belt=1.10, hood=1.06, nose=.97, deck=1.11, tail=1.09, rock=.38, ax=(.86, 3.58), s=(1.50, 1.96, 4.52, 4.70), wr=.77, R=.375, doors=(1.62, 2.55, 3.40), pill=(.31, .61), trim='black', lamps='quad', hubs='slot', ex=('flares', 'rack'), bow=.04, rake=.02, arc=.02, waist=0., tyre=.12),
    bigsuv=dict(L=5.60, hw=1.01, yr=1.88, belt=1.18, hood=1.14, nose=1.05, deck=1.19, tail=1.17, rock=.42, ax=(.92, 4.20), s=(1.62, 2.12, 5.34, 5.54), wr=.84, R=.400, doors=(1.72, 2.76, 3.74), pill=(.28, .56), trim='chrome', lamps='quad', grille='bars', tails='tall', hubs='slot', bumper='big', ex=('steps', 'rack', 'clearance'), bow=.05, rake=.01, arc=.02, waist=0., tyre=.13),
    boxer=dict(L=4.05, hw=.88, yr=1.90, belt=1.22, hood=1.20, nose=1.14, deck=1.22, tail=1.21, rock=.48, ax=(.66, 3.06), s=(1.34, 1.52, 3.86, 3.92), wr=.82, R=.400, doors=(1.44, 2.32, 3.06), pill=(.36, .68), trim='black', lamps='round2', grille='bars', tails='tall', hubs='slot', bumper='big', ex=('flares', 'spare', 'bull', 'rack', 'steps'), bow=.01, rake=0., trake=0., tbow=.0, arc=.01, peak=.012, bulge=.03, waist=0., rc=.05, tap=.0, ttap=0., tyre=.13),
    # ---- pickups
    minitruck=dict(L=4.55, hw=.82, yr=1.56, belt=.98, hood=.95, nose=.85, deck=.97, tail=.97, rock=.31, ax=(.82, 3.44), s=(1.34, 1.92, 2.64, 2.78), wr=.68, R=.320, doors=(1.48, 2.48), pill=(), trim='black', lamps='wide', grille='bars', tails='tall', hubs='steel', bed=True, bow=.05, rake=.06, arc=.02, waist=0., hip=0.),
    pickup=dict(L=5.25, hw=.97, yr=1.76, belt=1.12, hood=1.08, nose=1.00, deck=1.10, tail=1.10, rock=.40, ax=(.90, 4.06), s=(1.58, 2.08, 2.94, 3.06), wr=.79, R=.380, doors=(1.70, 2.78), pill=(), trim='chrome', lamps='quad', grille='bars', tails='tall', hubs='steel', bed=True, bow=.05, rake=.02, arc=.02, waist=0., hip=0., tyre=.12),
    offroad=dict(L=5.20, hw=.98, yr=2.02, belt=1.38, hood=1.34, nose=1.25, deck=1.36, tail=1.36, rock=.66, ax=(.92, 4.04), s=(1.58, 2.08, 2.94, 3.06), wr=.79, R=.480, doors=(1.70, 2.78), pill=(), trim='black', lamps='quad', grille='bars', tails='tall', hubs='slot', bumper='big', bed=True, ex=('flares', 'bull', 'rollbar', 'clearance'), bow=.05, rake=.02, arc=.02, waist=0., hip=0., tyre=.17, rimk=.52),
    dually=dict(L=6.20, hw=1.00, yr=1.94, belt=1.26, hood=1.22, nose=1.13, deck=1.24, tail=1.24, rock=.50, ax=(.96, 4.86), s=(1.66, 2.16, 3.84, 3.96), wr=.82, R=.410, doors=(1.78, 2.82, 3.76), pill=(.50,), trim='chrome', lamps='quad', grille='bars', tails='tall', hubs='truck', bumper='big', truck=True, dual=True, cargo='flat', ex=('steps', 'clearance', 'bull'), bow=.05, rake=.01, arc=.02, waist=0., hip=0.),
    # ---- working trucks
    crewcab=dict(L=6.55, hw=1.00, yr=1.96, belt=1.27, hood=1.23, nose=1.14, deck=1.26, tail=1.26, rock=.50, ax=(.96, 5.06), s=(1.66, 2.16, 3.84, 3.96), wr=.82, R=.410, doors=(1.78, 2.82, 3.76), pill=(.50,), trim='chrome', lamps='quad', grille='bars', tails='tall', hubs='truck', bumper='big', bed=True, dual=True, ex=('steps', 'clearance'), bow=.05, rake=.01, ttap=0., arc=.02, waist=0., hip=0.),
    tow=dict(L=6.70, hw=1.03, yr=2.24, belt=1.48, hood=1.45, nose=1.36, deck=1.48, tail=1.48, rock=.58, ax=(1.02, 4.86), s=(1.66, 2.06, 3.02, 3.12), wr=.88, R=.470, doors=(1.78, 2.86), pill=(), trim='chrome', lamps='quad', grille='bars', tails='tall', hubs='truck', bumper='big', truck=True, dual=True, cargo='wreck', ex=('bull', 'steps', 'clearance'), bow=.06, rake=0., peak=.03, bulge=.055, bulgew=.52, arc=.025, waist=0., hip=.0, rc=.07, tyre=.125),
    boxtruck=dict(L=7.20, hw=1.02, yr=2.16, belt=1.40, hood=1.34, nose=1.24, deck=1.40, tail=1.40, rock=.54, ax=(1.00, 5.30), s=(1.36, 1.86, 2.72, 2.82), wr=.88, R=.430, doors=(1.52, 2.56), pill=(), trim='black', lamps='wide', grille='bars', tails='tall', hubs='truck', bumper='big', truck=True, dual=True, cargo='box', boxh=3.25, ex=('steps', 'clearance'), bow=.05, rake=.02, arc=.02, waist=0., hip=0.),
    flatbed=dict(L=7.20, hw=1.03, yr=2.20, belt=1.44, hood=1.40, nose=1.30, deck=1.44, tail=1.44, rock=.58, ax=(1.02, 5.20), s=(1.60, 2.04, 2.96, 3.06), wr=.88, R=.450, doors=(1.74, 2.80), pill=(), trim='chrome', lamps='round2', grille='egg', tails='tall', hubs='truck', bumper='big', truck=True, dual=True, cargo='flat', ex=('steps', 'clearance'), bow=.07, rake=0., bulge=.05, peak=.03, arc=.02, waist=0., hip=0.),
    ambulance=dict(L=6.50, hw=1.01, yr=2.06, belt=1.26, hood=1.18, nose=1.08, deck=1.26, tail=1.26, rock=.44, ax=(1.00, 4.90), s=(1.40, 1.94, 2.78, 2.88), wr=.86, R=.400, doors=(1.54, 2.62), pill=(), trim='chrome', lamps='quad', grille='egg', tails='tall', hubs='truck', bumper='big', truck=True, dual=True, cargo='ambulance', boxh=2.78, ex=('steps',), bow=.06, rake=.03, arc=.02, waist=0., hip=0.),
    garbage=dict(L=8.00, hw=1.10, yr=2.62, belt=1.66, hood=1.50, nose=1.42, deck=1.66, tail=1.66, rock=.66, ax=(1.20, 5.50), s=(.62, .96, 2.12, 2.20), wr=1.00, R=.520, doors=(.90, 1.86), pill=(), trim='black', lamps='round4', grille='bars', tails='tall', hubs='truck', bumper='big', truck=True, dual=True, cargo='garbage', boxh=3.20, ex=('bull', 'clearance', 'beacons'), bow=.03, rake=0., arc=.02, waist=0., hip=0., rc=.10, tyre=.14),
    step=dict(L=6.10, hw=1.06, yr=2.62, belt=1.34, hood=1.12, nose=1.02, deck=1.34, tail=1.32, rock=.44, ax=(.90, 4.62), s=(.74, 1.14, 5.98, 6.06), wr=.99, R=.400, doors=(.92, 1.86), pill=(.17,), trim='black', lamps='round2', grille='bars', tails='tall', hubs='steel', bumper='big', panel=True, bow=.03, rake=.02, trake=.01, tbow=.01, tap=0., ttap=0., arc=.03, waist=0., hip=0., tyre=.12),
    armored=dict(L=6.20, hw=1.10, yr=2.56, belt=1.52, hood=1.34, nose=1.26, deck=1.52, tail=1.50, rock=.56, ax=(1.02, 4.70), s=(1.10, 1.44, 6.08, 6.14), wr=1.04, R=.470, doors=(1.26, 2.20), pill=(.17,), trim='black', lamps='round2', grille='bars', tails='tall', hubs='truck', bumper='big', panel=True, ex=('bull', 'rivets', 'steps', 'clearance'), bow=.02, rake=0., trake=0., tbow=0., tap=0., ttap=0., arc=.015, waist=0., hip=0., rc=.05, tyre=.15),
    bus=dict(L=8.20, hw=1.14, yr=2.78, belt=1.52, hood=1.36, nose=1.26, deck=1.52, tail=1.50, rock=.50, ax=(1.10, 6.00), s=(1.24, 1.60, 7.98, 8.08), wr=1.04, R=.470, doors=(1.40, 2.20), pill=(.16, .28, .40, .52, .64, .76, .88), trim='black', lamps='round2', grille='bars', tails='tall', hubs='truck', bumper='big', ex=('bands', 'clearance'), bow=.03, rake=0., trake=0., tbow=.02, tap=0., ttap=0., arc=.02, waist=0., hip=0., tyre=.15))
# What stands on the back of a truck: start, end (from the nose), half width, bottom, top.
LOAD = dict(box=lambda c: (c['s'][3] + .10, c['L'] - .02, c['hw'] + .10, c['rock'] + .62, c['boxh']), garbage=lambda c: (c['s'][3] + .12, c['L'] - .02, c['hw'] + .08, c['rock'] + .50, c['boxh']),
    ambulance=lambda c: (c['s'][3] + .04, c['L'] - .02, c['hw'] + .06, c['rock'] + .18, c['boxh']), flat=lambda c: (c['s'][3] + .08, c['L'] - .02, c['hw'] + .10, c['rock'] + .52, c['rock'] + .78))
def seat_plates(m, truck):
    """Stands each plate upright, just proud of whatever is behind it, so no bumper cuts through it."""
    T = []
    for mat, d in m.p.items():
        if mat != 'plate' and 'glass' not in mat: P = np.concatenate(d[0]); T.append(P[np.concatenate(d[3]).reshape(-1, 3)])
    T = np.concatenate(T); T = T[(T[:, :, 0].min(1) < .2) & (T[:, :, 0].max(1) > -.2)]; A, B, C = T[:, 0], T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
    det = B[:, 0] * C[:, 1] - B[:, 1] * C[:, 0]; ok = np.abs(det) > 1e-10; A, B, C, det = A[ok], B[ok], C[ok], det[ok]; P = np.concatenate(m.p['plate'][0]).copy()
    for i, sg in ((0, -1), (4, 1)):
        if sg > 0 and truck: continue
        y = P[i:i + 4, 1].mean(); best = -9.
        for px in np.linspace(-.155, .155, 7):
            for qy in np.linspace(y - .078, y + .078, 9):
                dx, dy = px - A[:, 0], qy - A[:, 1]; u = (dx * C[:, 1] - dy * C[:, 0]) / det; v = (B[:, 0] * dy - B[:, 1] * dx) / det; hit = (u >= 0) & (v >= 0) & (u + v <= 1)
                if hit.any(): best = max(best, (sg * (A[hit, 2] + u[hit] * B[hit, 2] + v[hit] * C[hit, 2])).max())
        if best > -9.: P[i:i + 4, 2] = sg * (best + .008); up = P[i:i + 4, 1] > y; P[i:i + 4, 1] = np.where(up, y + .078, y - .078)
    m.p['plate'][0] = [P]


def warp(m, c, k, lamps):
    """Bends the finished body into a car's real curves. Everything on the body moves together, so lamps and trim stay in place."""
    L, hw, z0, (s1, s2, s3, s4), yb, yr, by, rock = k['L'], k['hw'], k['z0'], k['s'], k['yb'], k['yr'], k['by'], k['rock']
    g = lambda s, a, w: np.exp(-((s - a) / w)**2); truck = c.get('truck', False); ax = c['ax']
    bow, tbow, rake, trake, tap, ttap = c.get('bow', .07), c.get('tbow', .05), c.get('rake', .10), c.get('trake', .08), c.get('tap', .035), c.get('ttap', .03); hip, waist, kick, wedge = c.get('hip', .012), c.get('waist', .008), c.get('kick', 0.), c.get('wedge', .02); peak, tpeak, bulge, arc = c.get('peak', .016), c.get('tpeak', .010), c.get('bulge', .018), c.get('arc', .030)
    if truck: tbow = trake = ttap = kick = wedge = tpeak = 0.
    def f(P):
        x, y, z = P[:, 0].copy(), P[:, 1].copy(), P[:, 2].copy(); s = z + z0; u = np.abs(x) / hw; low = 1 - sm(yb + .02, yb + .45, y)
        wf = 1 - sm(0, .95, s); wt = 1 - sm(0, .95, L - s); above = np.clip(y - by, -.3, 1.2)
        z = z + wf * (bow * np.minimum(u, 1.1)**2.4 + rake * above) - wt * (tbow * np.minimum(u, 1.1)**2.4 + trake * np.clip(above, -.3, .75))
        wy = sm(rock + .22, yb - .06, y) * low; mid = (ax[0] + ax[1]) / 2; rear = 0. if truck else 1.
        x = x * (1 - tap * (1 - sm(0, .85, s)) - ttap * (1 - sm(0, .85, L - s)) + low * sm(rock - .02, rock + .25, y) * (hip * rear * g(s, ax[1], .55) + hip * .7 * g(s, ax[0], .48) - waist * g(s, mid, .75)))
        y2 = y + wy * (kick * sm(ax[1] - 1.05, ax[1] - .10, s) + wedge * np.clip((s - s1) / (L - s1), 0, 1))
        top = sm(yb - .22, yb - .10, y) * low; ridge = np.exp(-((u - .88) / .10)**2)
        hood = top * (1 - sm(s1 - .30, s1 - .02, s)) * sm(-.05, .35, s); y2 = y2 + hood * (peak * ridge + bulge * np.clip(1 - (u / c.get('bulgew', .42))**4, 0, 1))
        if not c.get('bed') and not truck: y2 = y2 + top * sm(s4 + .02, s4 + .30, s) * (1 - sm(L - .30, L - .02, s)) * tpeak * ridge
        t = np.clip((s - s2) / (s3 - s2), 0, 1); y2 = y2 + sm(yb + .10, yr - .04, y) * arc * np.sin(np.pi * t)
        return np.stack([x, y2, z], -1)
    for mat, d in m.p.items():
        P = np.concatenate(d[0]); N = np.concatenate(d[1]); e = 1e-4; J = np.stack([(f(P + np.eye(3)[q] * e) - f(P - np.eye(3)[q] * e)) / (2 * e) for q in range(3)], -1); a, b, cc = J[:, :, 0], J[:, :, 1], J[:, :, 2]
        n = np.cross(b, cc) * N[:, :1] + np.cross(cc, a) * N[:, 1:2] + np.cross(a, b) * N[:, 2:]; d[0] = [f(P)]; d[1] = [n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)]; d[2] = [np.concatenate(d[2])]; d[3] = [np.concatenate(d[3])]
    for q in lamps.values():
        for l in q: l[:] = [float(v) for v in f(np.array([l]))[0]]
def rear_wheel(R, hw, rr):
    """The deep-dished outer face of a twin rear wheel, with the inner tyre behind it."""
    t = Mesh()
    for o in (0., -(hw * 2 + .035)): t.lathe('tire', [(o - hw + .02, rr), (o - hw, rr + .02), (o - hw - .004, (R + rr) / 2), (o - hw + .008, R - .022), (o - hw + .028, R - .003), (o, R + .001), (o + hw - .028, R - .003), (o + hw - .008, R - .022), (o + hw + .004, (R + rr) / 2), (o + hw, rr + .02), (o + hw - .02, rr)], 48, flip=True)
    t.lathe('rim', [(hw - .02, rr), (hw - .004, rr - .006), (hw - .02, rr - .022), (-.02, rr - .040), (-.055, rr * .74), (-.062, rr * .50), (-.010, rr * .40), (hw * .55, rr * .36), (hw * .70, rr * .28), (hw * .74, .001)], 48, flip=True)
    for q in range(8): a = q / 8 * 2 * np.pi; t.rbox('under', (-.052, np.cos(a) * rr * .64, np.sin(a) * rr * .64), (.012, .05, .06), .012, rx(a)); t.rbox('chrome', (-.040, np.cos(a + .39) * rr * .46, np.sin(a + .39) * rr * .46), (.04, .022, .022), .006)
    t.lathe('under', [(-hw * 3, rr), (-hw * 3, 0)], 32, flip=True); return t
def extras(m, name, c, k):
    L, hw, R, z0, (s1, s2, s3, s4), yb, yr, wb, wr, by, Ra, ex, tm, lamps, dual, cargo = (k[q] for q in ('L', 'hw', 'R', 'z0', 's', 'yb', 'yr', 'wb', 'wr', 'by', 'Ra', 'ex', 'tm', 'lamps', 'dual', 'cargo')); fz = L - z0; two = (1, -1); hy = c['hood']; mid = (s2 + s3) / 2 - z0
    if 'scoop' in ex: m.rbox('paint', (0, hy + .035, s1 * .62 - z0), (.52, .10, .62), .035, taper=(.82, .72)); m.rbox('under', (0, hy + .048, s1 * .62 - z0 - .285), (.40, .034, .03), .008)
    if 'vents' in ex:
        for sx in two:
            for q in range(5): m.rbox('trim', (sx * hw * .45, hy + .012, s1 * .60 - z0 + q * .055), (.26, .012, .022), .004)
    if 'lip' in ex: a = np.linspace(-1, 1, 25); m.tube('paint', np.stack([a * hw * .84, np.full(25, c['tail'] + .035), fz - .06 - .05 * a**4 * 2], -1), .030, 10)
    if 'wing' in ex:
        m.rbox('paint', (0, c['deck'] + .17, fz - .20), (hw * 1.72, .030, .20), .014, rx(.10))
        for sx in two: m.rbox('paint', (sx * hw * .70, c['deck'] + .08, fz - .18), (.035, .18, .15), .014)
    if 'rack' in ex:
        for sx in two: zz = np.linspace(s2 + .25, s3 - .15, 12) - z0; m.tube('chrome', np.stack([np.full(12, sx * wr * .82), np.full(12, yr + .055), zz], -1), .012, 8)
        for z in np.linspace(s2 + .30, s3 - .20, 4): m.tube('chrome', [[-wr * .82, yr + .055, z - z0], [0, yr + .065, z - z0], [wr * .82, yr + .055, z - z0]], .010, 8)
    if 'louvre' in ex:
        for t in np.linspace(.12, .90, 9): a = np.linspace(-.90, .90, 15); P = k['cross'](False, a, np.full(15, t)); m.grid('trim', np.stack([P + [0, .015, .02], P + [0, .035, .085]], 0), None, None, False); m.grid('trim', np.stack([P + [0, .015, .02], P + [0, .035, .085]], 0), None, None, True)
    if 'flares' in ex:
        for ax in c['ax']:
            for sx in two: a = np.linspace(-.18, np.pi + .18, 26); m.tube('trim', np.stack([np.full(26, sx * (hw + .012)), R + .015 + (Ra + .025) * np.sin(a), ax - z0 + (Ra + .025) * np.cos(a)], -1), .034, 8)
    if 'skirts' in ex:
        for sx in two: m.rbox('trim', (sx * (hw - .02), c['rock'] + .03, (c['ax'][0] + c['ax'][1]) / 2 - z0), (.07, .12, c['ax'][1] - c['ax'][0] - Ra * 2 - .06), .02)
    if 'steps' in ex:
        for sx in two: m.rbox('grate', (sx * (hw + .03), c['rock'] - .02, (s1 + min(s4, c['ax'][1] - Ra)) / 2 - z0), (.20, .035, min(s4, c['ax'][1] - Ra) - s1 + .05), .012)
    if 'spare' in ex: q = Mesh(); q.lathe('tire', [(-.10, .05), (-.10, R * .9), (-.07, R), (.07, R), (.10, R * .9), (.10, .05)], 40, flip=True); q.lathe('trim', [(.102, R * .92), (.112, R * .7), (.112, .001)], 40, flip=True); spin(m, q, (0, yb - .02, fz + .13), 1)
    if 'bull' in ex:  # push bar: two uprights and three rails with rubber faces
        zz = -z0 - .17
        for sx in two: m.tube('steel', [[sx * hw * .42, by - .16, zz + .08], [sx * hw * .42, by + .05, zz], [sx * hw * .42, c['nose'] + .02, zz + .02], [sx * hw * .42, c['nose'] + .10, zz + .10]], .034, 10); m.rbox('trim', (sx * hw * .42, by + .10, zz - .035), (.075, .42, .03), .012); m.tube('steel', [[sx * hw * .42, by + .02, zz], [sx * hw * .80, by + .02, zz + .03], [sx * hw * .92, by + .10, zz + .14], [sx * hw * .92, c['nose'] - .06, zz + .16], [sx * hw * .78, c['nose'] + .0, zz + .05], [sx * hw * .42, c['nose'] + .0, zz + .02]], .024, 10)
        for y in (by + .02, (by + c['nose']) / 2, c['nose'] + .02): m.tube('steel', [[-hw * .42, y, zz + .01], [hw * .42, y, zz + .01]], .026, 10)
    if 'fogs' in ex:
        for sx in two: m.disc('trim', (sx * hw * .30, by + .01, -z0 - .125), .072, .01); m.disc('reflector', (sx * hw * .30, by + .01, -z0 - .134), .062, .016)
    if 'rollbar' in ex:
        z = s4 + .28 - z0; m.tube('steel', [[-hw * .74, c['deck'] - .3, z], [-hw * .74, yr - .02, z], [-hw * .60, yr + .10, z], [hw * .60, yr + .10, z], [hw * .74, yr - .02, z], [hw * .74, c['deck'] - .3, z]], .032, 10)
        for x in (-.42, -.14, .14, .42): m.disc('chrome', (x, yr + .21, z - .05), .085, .012); m.disc('reflector', (x, yr + .21, z - .06), .076, .02); m.rbox('trim', (x, yr + .21, z), (.15, .15, .09), .03)
    if 'antenna' in ex:
        for x in (-.3, .3): m.tube('trim', [[x, c['deck'] + .01, fz - .45], [x, c['deck'] + .75, fz - .30]], .003, 5)
        m.rbox('trim', (-hw * .72, yb + .17, s1 - z0 + .02), (.05, .05, .10), .015); m.disc('reflector', (-hw * .80, yb + .19, s1 - z0 - .02), .07, .02); m.disc('chrome', (-hw * .80, yb + .19, s1 - z0 + .0), .078, .01)
    if 'ornament' in ex: m.rbox('chrome', (0, c['nose'] + .09, .16 - z0), (.012, .09, .05), .005); m.rbox('chrome', (0, c['nose'] + .035, .5 * s1 - z0), (.014, .012, s1 * .75), .004)
    if 'rivets' in ex:
        for y in np.linspace(yb + .06, yr - .10, 3):
            for sx in two: m.tube('steel', np.stack([np.full(6, sx * (wb + .012 - (wb - wr) * (y - yb) / (yr - yb))), np.full(6, y), np.linspace(s2 + .85, s3 - .05, 6) - z0], -1), .014, 6)
        for z in np.linspace(s2 + .9, s3 - .1, 5):
            for sx in two: m.tube('steel', [[sx * (hw + .008), c['rock'] + .1, z - z0], [sx * (hw + .012), yb, z - z0], [sx * (wr + .02), yr - .06, z - z0]], .014, 6)
    if 'beacons' in ex:
        m.rbox('trim', (0, yr + .035, s2 + .25 - z0), (1.30, .05, .22), .015)
        for sx in two: m.rbox('beacon', (sx * .45, yr + .11, s2 + .25 - z0), (.34, .11, .20), .035, k=5)
    if 'bands' in ex:
        for y in (c['rock'] + .42, yb - .06):
            for sx in two: m.tube('trim', [[sx * (hw + .010), y, .35 + c['ax'][0] + Ra - z0], [sx * (hw + .010), y, c['ax'][1] - Ra - .1 - z0]], .022, 8)
    if 'clearance' in ex:
        for x in np.linspace(-wr * .8, wr * .8, 5): m.rbox('lamp_turn', (x, yr + .022, s2 + .05 - z0), (.09, .04, .055), .014)
    if dual and c.get('bed'):  # wide bolt-on fenders over the twin wheels, flowing out of the bed sides
        a = np.linspace(-.02, np.pi + .02, 36); cz, cy, ow, yl = c['ax'][1] - z0, R + .015, hw + .165, c['rock'] - .02
        F = [(ow - .035, Ra + .006), (ow - .006, Ra + .004), (ow + .004, Ra + .022), (ow + .002, Ra + .055), (ow - .016, Ra + .095), (ow - .050, Ra + .130), (ow - .095, Ra + .155), (hw - .045, Ra + .172)]
        for sx in two:
            Q = np.stack([np.stack([np.full(36, sx * x), np.maximum(cy + q * np.sin(a), yl), cz + (q + (q - Ra) * .9) * np.cos(a)], -1) for x, q in F], 0); m.grid('paint', Q, None, None, sx > 0); U = Q[[0, -1]] - np.array([0, .012, 0]); m.grid('under', U, None, None, sx < 0)
            for zz, mt in ((-1, 'lamp_turn'), (1, 'lamp_tail')): m.rbox(mt, (sx * (ow + .001), cy + (Ra + .045) * np.sin(.62), cz + zz * (Ra + .085) * np.cos(.62)), (.018, .030, .070), .008)
            m.rbox('trim', (sx * (ow - .19), R * .92, cz + Ra + .13), (.36, .46, .014), .005)  # mud flap
    if not c.get('truck'): return
    # ---- chassis behind the cab
    m.rbox('paint', (0, (c['rock'] + yb) / 2 + .03, s4 - z0 + .01), (hw * 1.93, yb - c['rock'] - .02, .05), .015); fl = c['rock'] + .46
    for sx in two: m.rbox('under', (sx * .42, c['rock'] + .22, (s4 + L) / 2 - z0), (.10, .22, L - s4 - .06), .015)
    m.lathe('under', [(-.9, .05), (-.9, .09), (-.25, .09), (-.18, .19), (.18, .19), (.25, .09), (.9, .09), (.9, .05)], 20, (0, R + .01, c['ax'][1] - z0))
    for sx in two:
        m.lathe('steel', [(-.30, .02), (-.30, .26), (.30, .26), (.30, .02)], 24, (0, 0, 0)) if False else m.rbox('steel', (sx * (hw - .20), c['rock'] + .14, s4 + .42 - z0), (.34, .32, .60), .06)
        ow = hw + (.15 if dual else .05); a = np.linspace(-.10, np.pi + .10, 26); cz, cy, r_ = c['ax'][1] - z0, R + .02, Ra + .05
        if cargo in (None, 'wreck', 'flat'):  # round mudguards over the rear wheels
            Fm = np.stack([np.stack([np.full(26, sx * x), cy + q * np.sin(a), cz + q * 1.04 * np.cos(a)], -1) for x, q in ((ow - .02, r_ - .05), (ow, r_ - .03), (ow, r_), (ow - .03, r_ + .03), (hw - .34, r_ + .035))], 0); m.grid('paint', Fm, None, None, sx > 0); m.grid('under', Fm - [sx * .008, .008, 0], None, None, sx < 0)
        m.rbox('trim', (sx * (ow - .22), R * .95, cz + Ra + .16), (.40, .50, .014), .005)  # mud flap
        ty = c['rock'] + .30; m.rbox('trim', (sx * hw * .80, ty, fz - .03), (.34, .15, .06), .015); m.rbox('lamp_tail', (sx * hw * .85, ty, fz + .008), (.18, .11, .03), .01); m.rbox('lamp_rev', (sx * hw * .67, ty, fz + .008), (.09, .11, .03), .01); lamps['tail'].append([sx * hw * .85, ty, fz + .03])
    m.rbox('steel', (0, c['rock'] + .16, fz - .04), (hw * 1.9, .12, .10), .02)
    if cargo == 'wreck': wrecker(m, c, hw, z0, s2, s3, s4, yr, L, R, Ra)
    elif cargo in LOAD:
        a0, a1, w, y0, y1 = LOAD[cargo](c); zc = (a0 + a1) / 2 - z0; ln = a1 - a0; hh = y1 - y0; m.rbox('steel', (0, y0 - .05, zc), (w * 1.9, .09, ln - .04), .012)
        if cargo == 'box':
            m.rbox('cargo', (0, (y0 + y1) / 2, zc), (w * 2, hh, ln), .035, k=4)
            for sx in two:
                for z in np.arange(a0 + .30, a1 - .1, .42): m.rbox('cargo', (sx * (w + .004), (y0 + y1) / 2, z - z0), (.016, hh - .16, .035), .005)
                for y in (y0 + .03, y1 - .03): m.rbox('chrome', (sx * w, y, zc), (.03, .06, ln + .01), .008)
                m.rbox('chrome', (sx * (w - .02), (y0 + y1) / 2, a1 - z0), (.06, hh, .03), .008); m.rbox('lamp_turn', (sx * (w + .006), y1 - .07, a0 + .1 - z0), (.02, .05, .09), .006); m.rbox('lamp_tail', (sx * (w - .10), y1 - .07, a1 - z0 + .012), (.10, .05, .02), .006)
            for y in np.arange(y0 + .12, y1 - .12, .30): m.rbox('cargo', (0, y, a1 - z0 + .006), (w * 1.84, .27, .02), .008)
            m.rbox('chrome', (0, y0 + .20, a1 - z0 + .025), (.30, .05, .03), .01)
        elif cargo == 'ambulance':
            m.rbox('cargo', (0, (y0 + y1) / 2, zc), (w * 2, hh, ln), .07, k=5)
            for sx in two:
                m.rbox('stripe', (sx * (w + .003), y0 + hh * .42, zc), (.010, .20, ln - .10), .004); m.rbox('glass', (sx * (w + .004), y1 - .42, a0 + .75 - z0), (.012, .34, .60), .004); m.rbox('beacon', (sx * (w - .16), y1 + .03, a0 + .10 - z0), (.26, .11, .16), .03, k=4); m.rbox('beacon', (sx * (w - .16), y1 - .08, a1 - z0 + .01), (.20, .10, .05), .02, k=4); m.rbox('glass', (sx * w * .42, y1 - .50, a1 - z0 + .004), (.52, .42, .012), .004); m.rbox('chrome', (sx * .06, y0 + hh * .42, a1 - z0 + .02), (.03, .26, .03), .01)
            m.rbox('trim', (0, (y0 + y1) / 2, a1 - z0 + .002), (.012, hh - .10, .012), .003); m.rbox('stripe', (0, y0 + hh * .24, a1 - z0 + .002), (w * 1.9, .14, .010), .004); m.rbox('beacon', (0, yr + .10, s2 + .22 - z0), (1.15, .12, .20), .035, k=5)
        elif cargo == 'garbage':
            b = a1 - 1.05; m.rbox('paint', (0, (y0 + y1) / 2, (a0 + b) / 2 - z0), (w * 2, hh, b - a0), .10, k=5)
            for z in np.linspace(a0 + .15, b - .15, 7):
                for sx in two: m.rbox('paint', (sx * (w + .02), (y0 + y1) / 2, z - z0), (.06, hh - .12, .08), .015)
                m.rbox('paint', (0, y1 + .015, z - z0), (w * 1.9, .05, .08), .015)
            for sx in two:  # the hopper: tall cheeks sloping down to the loading sill
                q = np.array([[b, y0 - .22], [b, y1 + .10], [b + .45, y1 + .10], [a1 - .02, y0 + hh * .46], [a1, y0 - .22]]); 
                for x in (w, w - .07): P = np.stack([np.full(5, sx * x), q[:, 1], q[:, 0] - z0], -1); C = np.repeat(P.mean(0)[None], 5, 0); m.grid('paint', np.stack([C, P], 0)[:, [0, 1, 2, 3, 4]], None, None, False, np.tile([float(sx), 0, 0], (2, 5, 1))); m.grid('paint', np.stack([np.repeat(P.mean(0)[None], 2, 0), P[[4, 0]]], 0), None, None, False, np.tile([float(sx), 0, 0], (2, 2, 1)))
                m.tube('steel', [[sx * (w + .05), y0 + .25, b + .10 - z0], [sx * (w + .05), y1 - .05, b + .36 - z0]], .045, 10); m.tube('chrome', [[sx * (w + .05), y0 - .10, b + .04 - z0], [sx * (w + .05), y0 + .25, b + .10 - z0]], .026, 8); m.tube('steel', [[sx * (w + .03), y0 + .30, a1 - .04 - z0], [sx * (w + .10), y0 + .32, a1 + .02 - z0], [sx * (w + .10), y0 + .95, a1 - .16 - z0], [sx * (w + .02), y0 + .97, a1 - .20 - z0]], .018, 8)
            for (za, ya, zb_, yb_) in ((b, y1 + .10, b + .45, y1 + .10), (b + .45, y1 + .10, a1 - .28, y0 + hh * .74)): P = np.array([[[-w, ya, za - z0], [-w, yb_, zb_ - z0]], [[w, ya, za - z0], [w, yb_, zb_ - z0]]]); m.grid('paint', P, None, None, False); m.grid('paint', P, None, None, True)
            m.rbox('steel', (0, y0 - .16, a1 - .30 - z0), (w * 1.92, .14, .62), .03); m.rbox('under', (0, y0 + hh * .30, b + .06 - z0), (w * 1.9, hh * .75, .04), .01); m.rbox('stripe', (0, y0 - .16, a1 + .012 - z0), (w * 1.9, .10, .012), .004)
        elif cargo == 'flat':
            m.rbox('wood', (0, y0 + .02, zc), (w * 2, .07, ln), .012); m.rbox('steel', (0, y0 + .50, a0 + .05 - z0), (w * 1.9, 1.0, .05), .015)
            for x in np.linspace(-w * .9, w * .9, 6): m.rbox('steel', (x, y0 + .52, a0 + .01 - z0), (.05, 1.06, .05), .01)
            for sx in two:
                m.rbox('steel', (sx * w, y0 + .02, zc), (.05, .11, ln + .02), .012)
                for z in np.arange(a0 + .5, a1 - .1, .75): m.rbox('wood', (sx * (w - .03), y0 + .22, z - z0), (.05, .40, .08), .008)
                for y in (y0 + .17, y0 + .36): m.rbox('wood', (sx * (w - .005), y, zc + .1), (.025, .12, ln - .3), .006)
            for (x, z, sy_) in ((-.45, a0 + .75, .55), (.38, a0 + .85, .75), (-.10, a0 + 1.75, .45)): m.rbox('tarp', (x, y0 + .05 + sy_ / 2, z - z0), (.78, sy_, .82), .10, k=5)
def spin(m, q, at, s):
    """Adds a lathe made about X so that it faces along Z."""
    for mat, (P, N, U, I, _) in q.p.items(): T = np.array([[0, 0, s], [0, 1, 0], [-s, 0, 0.]]); m.add(mat, np.concatenate(P) @ T.T.T + np.array(at), np.concatenate(N) @ T, np.concatenate(U), np.concatenate(I))
def wrecker(m, c, hw, z0, s2, s3, s4, yr, L, R, Ra):
    """Heavy twin-boom wrecker body: steel deck between tool bodies, A-frame mast, two booms, winches, wheel lift."""
    fz = L - z0; two = (1, -1); fl = c['rock'] + .52; ow = hw + .15; ca = c['ax'][1]; top = R * 2 + .30
    m.rbox('grate', (0, fl + .06, (s4 + L) / 2 - z0), (hw * 1.5, .05, L - s4 - .16), .01)
    for sx in two:
        x = sx * (ow - .20)  # tool bodies in front of, above and behind the wheels
        for (a, b, y0, y1) in ((s4 + .10, ca - Ra - .10, c['rock'] + .10, top), (ca + Ra + .10, L - .04, c['rock'] + .24, top), (s4 + .10, L - .04, top - .16, top + .02)): m.rbox('paint', (x, (y0 + y1) / 2, (a + b) / 2 - z0), (.40, y1 - y0, b - a), .025, k=4)
        zf = s4 + .10; m.rbox('trim', (sx * (ow + .001), c['rock'] + .42, (zf + ca - Ra - .10) / 2 - z0), (.010, top - c['rock'] - .42, ca - Ra - .30 - zf), .004); m.rbox('paint', (sx * (ow + .003), c['rock'] + .42, (zf + ca - Ra - .10) / 2 - z0), (.014, top - c['rock'] - .45, ca - Ra - .33 - zf), .005); m.rbox('chrome', (sx * (ow + .013), c['rock'] + .50, (zf + ca - Ra - .10) / 2 - z0), (.015, .05, .13), .006)
        m.rbox('grate', (x, top + .03, (s4 + L) / 2 - z0), (.38, .016, L - s4 - .16), .004); m.rbox('chrome', (sx * ow, top + .015, (s4 + L) / 2 - z0), (.02, .035, L - s4 - .14), .006)
        for z in (s4 + .22, L - .20): m.rbox('lamp_turn', (sx * (ow + .004), top - .07, z - z0), (.02, .045, .10), .008)
        # mast legs and booms
        mz = ca - .55 - z0; my = top + 1.02
        m.rbox('steel', (sx * .40, (fl + my) / 2, mz), (.12, my - fl, .16), .02); m.tube('steel', [[sx * .40, my - .06, mz], [sx * .40, fl + .05, mz - .72]], .055, 10); m.tube('steel', [[sx * .40, my - .20, mz + .04], [sx * .40, fl + .05, mz + .80]], .045, 10)
        p0 = np.array([sx * .34, my - .42, mz - .05]); p1 = np.array([sx * .20, my + .52, fz + .12]); beam(m, 'paint', p0, p1, .17); q = p0 + (p1 - p0) * .97; beam(m, 'steel', p0 + (p1 - p0) * .55, p1 + (p1 - p0) * .09, .115)
        tip = p1 + (p1 - p0) * .09; m.lathe('steel', [(-.05, .02), (-.05, .11), (-.025, .085), (.025, .085), (.05, .11), (.05, .02)], 24, tuple(tip), flip=True); m.tube('steel', [p0 + [0, .15, .1], tip + [0, .10, -.02]], .011, 6); #cables, hooks and lift move: see scripts/cars/tow_rig.gd
        m.tube('chrome', [[sx * .30, my - .85, mz + .10], p0 + (p1 - p0) * .42], .040, 10)
        m.lathe('steel', [(-.17, .02), (-.17, .17), (-.15, .17), (-.15, .11), (.15, .11), (.15, .17), (.17, .17), (.17, .02)], 26, (sx * .20, fl + .30, mz - .32), flip=True)
        m.tube('chrome', [[sx * hw * .92, c['rock'] + .3, s4 + .06 - z0], [sx * hw * .92, yr + .30, s4 + .06 - z0], [sx * hw * .92, yr + .42, s4 + .16 - z0]], .062, 14, mouth=True); m.tube('steel', [[sx * hw * .92, c['belt'] + .05, s4 + .06 - z0], [sx * hw * .92, yr - .15, s4 + .06 - z0]], .082, 14)
        m.rbox('trim', (sx * .62, fl + .02, fz + .03), (.10, .26, .07), .02)
    m.rbox('steel', (0, my - .04, mz), (1.16, .13, .18), .02); m.rbox('trim', (0, my + .06, mz), (1.30, .05, .22), .015)
    for sx in two: m.rbox('beacon', (sx * .46, my + .15, mz), (.34, .13, .20), .04, k=5); m.rbox('chrome', (sx * .16, my + .13, mz + .02), (.16, .13, .10), .02); m.rbox('reflector', (sx * .16, my + .13, mz + .075), (.13, .10, .02), .006)
    m.rbox('trim', (0, yr + .04, (s2 + s3) / 2 - z0), (1.42, .05, .26), .015)
    for sx in two: m.rbox('beacon', (sx * .50, yr + .125, (s2 + s3) / 2 - z0), (.34, .13, .22), .04, k=5)
    m.rbox('chrome', (0, yr + .12, (s2 + s3) / 2 - z0), (.52, .10, .16), .02)
def beam(m, mat, a, b, w):
    """A square steel beam from a to b."""
    d = b - a; l = np.linalg.norm(d); d = d / l; r = np.cross(d, [0, 1., 0]); r /= np.linalg.norm(r); u = np.cross(r, d); q = Mesh(); q.rbox(mat, (0, 0, 0), (w, w, l), .015); T = np.stack([r, u, -d], 0)
    for k, (P, N, U, I, _) in q.p.items(): m.add(k, np.concatenate(P) @ T + (a + b) / 2, np.concatenate(N) @ T, np.concatenate(U), np.concatenate(I))
def build(name, c):
    m = Mesh(); L, hw, R = c['L'], c['hw'], c['R']; s1, s2, s3, s4 = c['s']; yb, yr, wr = c['belt'], c['yr'], c['wr']; wb = hw - .075; Ra = R + .062; z0 = L / 2; rc = c.get('rc', .085); ex = c.get('ex', ()); cargo = c.get('cargo'); dual = c.get('dual', False); gp = 'vinyl' if 'vinyl' in ex else 'canvas' if 'softtop' in ex else 'paint'; roofm = gp; truck = c.get('truck', False); bed = c.get('bed', False); cabt = truck or bed
    S = np.unique(np.concatenate([np.linspace(0, .14, 9), np.linspace(.14, L - .14, 128), np.linspace(L - .14, L, 9), np.array([s1, s4])])); n = len(S)
    def width(s): e = np.minimum(s, L - s); return hw * (1 - .045 * (1 - sm(0, .9, s)) - .035 * (1 - sm(0, .9, L - s))) - rc * (1 - np.sqrt(np.clip(1 - (1 - np.clip(e / max(.14, rc * 1.5), 0, 1))**2, 0, 1)))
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
            m.rbox('paint', (sx * bw, (bf + bt) / 2, (b0 + b1) / 2), (.03, bt - bf, b1 - b0), .008); m.rbox('trim', (sx * (bw + .04), bt + .02, (b0 + b1) / 2), (.10, .02, b1 - b0 + .02), .008); m.rbox('grate', (sx * (bw - (.17 if dual else .10)), bf + .12, c['ax'][1] - z0), (.36 if dual else .22, .26 if dual else .24, .94 if dual else .84), .05)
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
            for sx in (1, -1): m.grid(gp if mat == 'paint' else mat, g * [sx, 1, 1], None, None, sx > 0)
            if mat == 'paint':
                for sx in (1, -1): m.grid('liner', side(a, t, .03) * [sx, 1, 1], None, None, sx < 0)
    def cross(front, a, t, off=0.): lo, hi = (s1, s2) if front else (s4, s3); z = lo + (hi - lo) * t; bow = (.13 if front else .09) * (1 - a * a) * (1 - .5 * t); x = a * (wb + (wr - wb) * t**1.12 + .016 * np.sin(np.pi * t)); return np.stack([x, yb + (yr - .035 - yb) * t + .035 * t * (1 - a * a) * 1. - off * .5, (z - bow + off if front else z + bow - off) - z0], -1)
    gv = float(np.hypot(yr - .035 - yb, s2 - s1)) * .75 / wb
    for front in (True, False):
        X = [-1, -.945, -.93, .93, .945, 1]; Tt2 = [0, .04, .06, .92, .945, 1]
        if solid and not front: X = [-1, -.8, -.785, .785, .8, 1]; Tt2 = [0, .30, .32, .80, .82, 1]
        for q in range(5):
            for tq in range(5):
                edge = q in (0, 4) or tq in (0, 4); mat = 'paint' if edge else ('glass_f' if front else 'glass') if (q == 2 and tq == 2) else 'trim'; a, t = np.meshgrid(np.linspace(X[q], X[q + 1], 15 if q == 2 else 3), np.linspace(Tt2[tq], Tt2[tq + 1], 11 if tq == 2 else 3), indexing='ij'); m.grid(gp if mat == 'paint' and not front else mat, cross(front, a, t, .008 if 'glass' in mat else 0), np.stack([a * .75, t * gv], -1), None, front)
                if mat == 'paint': m.grid('liner', cross(front, a, t, .03), None, None, not front)
    for front in (True, False):  # cowl: closes the step between the bonnet or boot lid and the foot of the glass
        a = np.linspace(-1, 1, 25); low = min(c['hood'] if front else c['deck'], yb) - .07; o = -1 if front else 1; T0 = cross(front, a, np.full(25, .01)); B0 = T0 * [1, 0, 1] + [0, low, o * .035]; T1 = T0 + [0, 0, o * .004]
        for flip in (True, False): m.grid('trim' if front else 'paint', np.stack([B0, T1], 1), None, None, flip)
    a, v = np.meshgrid(np.linspace(-1, 1, 25), np.linspace(0, 1, 18), indexing='ij'); F = cross(True, a[:, 0], np.ones(25)); K = cross(False, a[:, 0], np.ones(25)); roof = F[:, None] * (1 - v[..., None]) + K[:, None] * v[..., None]; roof[..., 1] += .030 * np.sin(np.pi * v) * (1 - a**4); m.grid(roofm, roof, None, None, True); m.grid('liner', roof - [0, .035, 0])
    for sx in (1, -1): zz = np.linspace(s2 + .05, s3 - .05, 14); m.tube('trim' if c['trim'] != 'chrome' else 'chrome', np.stack([np.full(14, sx * (wr + .004)), np.full(14, yr - .032), zz - z0], -1), .009, 6)
    if solid:  # roof ribs of the van
        for zz in np.linspace(s2 + .3, s3 - .3, 8): m.tube('paint', [[x, yr + .022 * (1 - (x / wr)**4) + .004, zz - z0] for x in np.linspace(-wr + .08, wr - .08, 9)], .012, 6)
    # bumpers wrap round the corners
    tm = {'chrome': 'chrome', 'dark': 'paint', 'black': 'trim'}[c['trim']]; by = c['rock'] + .19; soft = c.get('bumper') == 'soft'; big = c.get('bumper') == 'big'; bk = 1.45 if soft else 1.35 if big else 1.
    for e in (0, 1):
        if truck and e: continue
        x = np.linspace(-1, 1, 41); px = np.sign(x) * np.abs(x)**.8 * (hw + .015); dz = np.where(np.abs(x) > .86, ((np.abs(x) - .86) / .14)**2 * .30, 0) + .03 * x * x; z = (-.055 + dz) if not e else (L + .055 - dz); prof = [(-.0, -.085), (.045, -.08), (.062, -.05), (.066, 0), (.062, .045), (.04, .078), (-.0, .085), (-.05, .085)]; Q = np.zeros((41, len(prof), 3)); sg = -1 if not e else 1
        for j, (o, h) in enumerate(prof): Q[:, j] = np.stack([px, np.full(41, by + h * bk), z - z0 + sg * o * (1 - .6 * np.clip((np.abs(x) - .86) / .14, 0, 1))], -1)
        m.grid(tm, Q, None, None, not e); m.grid('under', Q * [.995, 1, 1] - [0, 0, sg * .006], None, None, bool(e)); m.tube('trim', np.stack([px * 1.004, np.full(41, by + .005), z - z0 + sg * .068 * (1 - .55 * np.clip((np.abs(x) - .86) / .14, 0, 1))], -1), .022, 8)
        for sx in (() if soft else (1, -1)): m.rbox('trim', (sx * hw * .42, by, (z.min() if not e else z.max()) - z0 + sg * .07), (.07, .19, .06), .02)
    # front end
    ny = c['nose']; gy = (by + .11 + ny - .05) / 2; gh = ny - .06 - by - .11; zf = -z0; lamps = dict(head=[], tail=[], turn=[])
    lm, gr = c['lamps'], c.get('grille', 'egg'); gw = hw * dict(quad=.62, slim=.5, wide=.52, round4=.46, round2=.60, popup=.42, aero=.40, stack=.58)[lm]; g2 = gh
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
            elif lm == 'stack':
                for hh in (-.24, .24): m.rbox('chrome', (x, gy + hh * gh, zf + .004), (lw * .80, gh * .46, .04), .010); m.rbox('reflector', (x, gy + hh * gh, zf - .012), (lw * .72, gh * .38, .02), .008); m.rbox('lamp_head', (x, gy + hh * gh, zf - .022), (lw * .72, gh * .38, .02), .008)
            elif lm == 'aero': m.rbox('trim', (x, gy + gh * .06, zf + .006), (lw * .90, gh * .70, .04), .03); m.rbox('reflector', (x, gy + gh * .06, zf - .010), (lw * .84, gh * .60, .02), .01); m.rbox('lamp_head', (x, gy + gh * .06, zf - .022), (lw * .86, gh * .62, .03), .014)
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
    else: py, pz = .62, L - z0 + .02; m.rbox('trim', (0, .80, pz - .022), (.35, .54, .025), .008) # bracket: the plate hangs from the frame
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
    m.tube('chrome', [[-hw * .55, c['rock'] + .02, L - z0 - .5], [-hw * .55, c['rock'] + .015, L - z0 + .03]], .027, 12, mouth=True); m.tube('trim', [[hw * .72, yb - .01, s1 - z0 - .25], [hw * .735, yb + .8, s1 - z0 - .05]], .0025, 5)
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
    extras(m, name, c, dict(L=L, hw=hw, R=R, z0=z0, s=(s1, s2, s3, s4), yb=yb, yr=yr, wb=wb, wr=wr, by=by, Ra=Ra, ex=ex, tm=tm, cross=cross, side=side, lamps=lamps, dual=dual, cargo=cargo, gy=gy, gh=gh))
    # wheel
    t = Mesh(); hwid = c.get('tyre', .112 if dual else .105); rr = R * c.get('rimk', .63)
    t.lathe('tire', [(-hwid + .02, rr), (-hwid, rr + .02), (-hwid - .004, (R + rr) / 2), (-hwid + .008, R - .022), (-hwid + .028, R - .003), (-hwid * .5, R), (0, R + .001), (hwid * .5, R), (hwid - .028, R - .003), (hwid - .008, R - .022), (hwid + .004, (R + rr) / 2), (hwid, rr + .02), (hwid - .02, rr)], 48, flip=True)
    cap = [(hwid - .02, rr), (hwid - .004, rr - .004), (hwid - .012, rr - .022), (hwid - .045, rr - .034), (hwid - .055, rr * .72), (hwid - .030, rr * .50), (hwid - .018, rr * .34), (hwid - .012, rr * .30), (hwid - .004, rr * .16), (hwid - .002, 0)]; t.lathe('rim', cap, 48, flip=True); t.lathe('under', [(hwid - .05, rr), (-hwid + .02, rr), (-hwid + .03, 0)], 32, flip=True); t.lathe('under', [(-hwid + .025, rr), (-hwid + .025, 0)], 32, flip=True)
    hub = c.get('hubs', 'slot')
    if 'whitewall' in ex: t.lathe('whitewall', [(hwid + .0035, R * .80), (hwid + .0055, R * .75), (hwid + .0045, R * .70)], 48, flip=True)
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
    elif hub == 'truck':  # deep steel wheel with the hub standing out of it
        t.lathe('rim', [(hwid - .050, rr * .56), (hwid + .010, rr * .44), (hwid + .022, rr * .30), (hwid + .040, rr * .26), (hwid + .044, .001)], 32, flip=True)
        for g in ring(8): t.rbox('under', (hwid - .044, np.cos(g) * rr * .74, np.sin(g) * rr * .74), (.014, .05, .06), .012, rx(g)); t.rbox('chrome', (hwid + .018, np.cos(g + .39) * rr * .38, np.sin(g + .39) * rr * .38), (.03, .022, .022), .006)
    if hub not in ('wire', 'cover', 'truck'):
        for q in range(5): g = q / 5 * 2 * np.pi; t.rbox('chrome', (hwid - .010, np.cos(g) * rr * .23, np.sin(g) * rr * .23), (.014, .017, .017), .005)
    warp(m, c, dict(L=L, hw=hw, z0=z0, s=(s1, s2, s3, s4), yb=yb, yr=yr, by=by, rock=c['rock'], hoody=c['hood']), lamps)
    seat_plates(m, bool(c.get('truck')))
    nodes = [('body', m, (0, 0, 0)), ('steering', w, st), ('wheel', t, (0, 0, 0))]
    if dual: nodes.append(('wheel2', rear_wheel(R, hwid, rr), (0, 0, 0)))
    tris = write_glb(f'{OUT}/{name}.glb', nodes)
    print(name, tris, 'tris'); d = dict(length=L, half_width=hw, height=yr, belt=yb, rock=c['rock'], wheel_radius=R, axles=[a - z0 for a in c['ax']], track=hw - hwid - .035, doors=[d - z0 for d in c['doors']][:4], hood=[s1 - z0], deck=[s4 - z0], roof=[s2 - z0, s3 - z0], steering=st, driver=[drv, sy + .02, sz - z0], passenger=[-drv, sy + .02, sz - z0], lamps=lamps, windshield=[s1 - z0, yb, s2 - z0, yr], glass_v=gv, glass_half=[wb, wr], wheel_half_width=hwid, lid=not (truck or bed or solid or s4 > L - .55))
    d['track2'] = hw + .02 - hwid if dual else d['track']; d['dual'] = hwid * 2 + .035 if dual else 0
    if dual: d['track2'] = hw + .115 - hwid - d['dual'] / 2
    if cargo and cargo in LOAD: q = LOAD[cargo](c); d['cargo'] = [q[0] - z0, q[1] - z0, q[2], q[3], q[4]]
    return d
if __name__ == '__main__':
    import sys
    from concurrent.futures import ProcessPoolExecutor
    pick = sys.argv[1:] or list(CARS)  # names on the command line rebuild only those
    old = json.load(open(f'{OUT}/cars.json')) if sys.argv[1:] and os.path.exists(f'{OUT}/cars.json') else {}
    with ProcessPoolExecutor(int(os.environ.get("JOBS", 6))) as pool: old.update(zip(pick, pool.map(build, pick, [CARS[k] for k in pick])))
    json.dump({k: old[k] for k in CARS if k in old}, open(f'{OUT}/cars.json', 'w'), indent=1)

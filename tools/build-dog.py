"""Sculpts the garage dog: a medium mutt out of smoothly joined round shapes, meshed, painted and hung on a skeleton whose bones all rest along the axes.
Writes assets/dog/dog.glb (surfaces fur, skin, eye, tongue, tooth; a second mesh collar) and assets/dog/dog.json (where the bones rest). Run from the project root."""
import numpy as np, json, struct, os
OUT = 'assets/dog'; os.makedirs(OUT, exist_ok=True); V = lambda *a: np.array(a, float); CELL = .0062
# ---- the bones: name, parent, where
B = [('root', None, V(0, 0, 0)), ('hips', 'root', V(0, .470, .215)), ('spine', 'hips', V(0, .490, .070)), ('chest', 'spine', V(0, .485, -.080)), ('neck', 'chest', V(0, .525, -.215)), ('head', 'neck', V(0, .672, -.318)), ('jaw', 'head', V(0, .655, -.350)),
     ('tail1', 'hips', V(0, .500, .305)), ('tail2', 'tail1', V(0, .492, .385)), ('tail3', 'tail2', V(0, .470, .465)), ('tail4', 'tail3', V(0, .448, .540))]
for s, q in ((-1, 'L'), (1, 'R')):
    B += [('ear' + q, 'head', V(s * .046, .748, -.318)), ('tip' + q, 'ear' + q, V(s * .064, .800, -.316)),
          ('arm' + q, 'chest', V(s * .070, .420, -.165)), ('fore' + q, 'arm' + q, V(s * .074, .282, -.112)), ('wrist' + q, 'fore' + q, V(s * .074, .108, -.128)), ('hand' + q, 'wrist' + q, V(s * .074, .036, -.142)),
          ('thigh' + q, 'hips', V(s * .066, .430, .225)), ('shin' + q, 'thigh' + q, V(s * .080, .272, .138)), ('hock' + q, 'shin' + q, V(s * .076, .140, .268)), ('foot' + q, 'hock' + q, V(s * .076, .034, .236))]
ID = {b[0]: i for i, b in enumerate(B)}; AT = {b[0]: b[2] for b in B}
# ---- the flesh: from, how thick, to, how thick, bone at each end, how softly it joins, how wide against its height
F = [(V(0, .452, -.150), .108, V(0, .462, -.020), .112, 'chest', 'spine', .05, .80), (V(0, .468, -.030), .108, V(0, .492, .130), .080, 'spine', 'hips', .05, .84), (V(0, .490, .110), .078, V(0, .478, .225), .086, 'hips', 'hips', .05, .92),
     (V(0, .520, -.100), .055, V(0, .530, .200), .046, 'chest', 'hips', .05, 1.), (V(0, .420, -.205), .066, V(0, .400, -.110), .070, 'chest', 'chest', .04, .85),
     (V(0, .505, -.190), .088, V(0, .612, -.278), .064, 'neck', 'neck', .05, .90), (V(0, .600, -.262), .062, V(0, .690, -.330), .054, 'neck', 'head', .04, .95),
     (V(0, .706, -.338), .058, V(0, .704, -.372), .052, 'head', 'head', .03, 1.08), (V(0, .684, -.385), .037, V(0, .674, -.462), .0265, 'head', 'head', .028, .96), (V(0, .700, -.395), .024, V(0, .689, -.470), .0165, 'head', 'head', .016, .9), (V(0, .681, -.470), .0215, V(0, .681, -.480), .019, 'head', 'head', .012, 1.05),
     (V(0, .492, .285), .034, V(0, .497, .340), .027, 'hips', 'tail1', .03, 1.), (V(0, .497, .340), .026, V(0, .489, .420), .023, 'tail1', 'tail2', .005, 1.), (V(0, .489, .420), .024, V(0, .468, .500), .021, 'tail2', 'tail3', .005, 1.), (V(0, .468, .500), .020, V(0, .438, .585), .008, 'tail3', 'tail4', .005, 1.)]
for s, q in ((-1, 'L'), (1, 'R')):
    x = lambda v, y, z: V(s * v, y, z)
    F += [(x(.026, .724, -.392), .017, x(.034, .720, -.376), .020, 'head', 'head', .014, 1.), (x(.036, .682, -.362), .033, x(.024, .672, -.400), .026, 'head', 'head', .022, 1.), (x(.0135, .668, -.440), .0205, x(.0125, .667, -.466), .0185, 'head', 'head', .012, 1.),
          (x(.055, .485, -.150), .055, x(.066, .400, -.178), .052, 'chest', 'arm' + q, .04, .80), (x(.066, .400, -.176), .048, x(.074, .290, -.112), .034, 'arm' + q, 'arm' + q, .03, .85), (x(.074, .300, -.106), .031, x(.074, .200, -.116), .0215, 'fore' + q, 'fore' + q, .012, 1.), (x(.074, .200, -.116), .0215, x(.074, .110, -.126), .0185, 'fore' + q, 'fore' + q, .003, 1.),
          (x(.074, .112, -.125), .0195, x(.074, .050, -.138), .0185, 'fore' + q, 'wrist' + q, .005, 1.05), (x(.074, .034, -.140), .0215, x(.074, .027, -.166), .0200, 'wrist' + q, 'hand' + q, .012, 1.25),
          (x(.056, .455, .215), .080, x(.070, .370, .185), .064, 'hips', 'thigh' + q, .04, .66), (x(.066, .400, .232), .062, x(.080, .285, .160), .042, 'thigh' + q, 'thigh' + q, .035, .72), (x(.080, .285, .150), .038, x(.077, .200, .212), .0245, 'shin' + q, 'shin' + q, .02, .85), (x(.077, .205, .210), .0235, x(.076, .146, .262), .0170, 'shin' + q, 'shin' + q, .004, .9), (x(.076, .150, .270), .0150, x(.076, .138, .264), .0170, 'hock' + q, 'hock' + q, .010, .9),
          (x(.076, .140, .262), .0165, x(.076, .050, .238), .0170, 'hock' + q, 'hock' + q, .005, 1.), (x(.076, .032, .236), .0205, x(.076, .026, .208), .0190, 'hock' + q, 'foot' + q, .012, 1.25)]
    for bx, bz, leg in ((.074, -.166, 'hand'), (.076, .208, 'foot')):
        for i, (o, f) in enumerate(((-.0225, .010), (-.0080, .0225), (.0080, .0225), (.0225, .010))): F.append((x(bx + o, .021, bz - f + .010), .0125, x(bx + o * 1.08, .0145, bz - f - .008), .0115, leg + q, leg + q, .004, 1.))
JAW = [(V(0, .650, -.352), .022, V(0, .6475, -.440), .0150, 'jaw', 'jaw', .015, 1.1), (V(0, .6475, -.440), .0150, V(0, .6500, -.457), .0120, 'jaw', 'jaw', .010, 1.15)]
CUT = [(V(s * .0335, .7105, -.4045), .0100, V(s * .0335, .7105, -.4045), .0100) for s in (-1, 1)] + [(V(s * .0095, .6825, -.4985), .0032, V(s * .0140, .6830, -.4935), .0026) for s in (-1, 1)]


def cone(P, a, ra, b, rb, wide=1.):
    k = V(1 / wide, 1, 1); a_, b_, p = a * k, b * k, P * k; ab = b_ - a_; L = max(ab @ ab, 1e-12); t = np.clip(((p - a_) @ ab) / L, 0, 1); return (np.linalg.norm(p - a_ - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)) * min(1., wide), t
def smin(a, b, k): h = np.maximum(k - np.abs(a - b), 0) / k; return np.minimum(a, b) - h * h * k * .25
def field(P, S, cut=False):
    d = None
    for a, ra, b, rb, _, _, k, w in S: e = cone(P, a, ra, b, rb, w)[0]; d = e if d is None else smin(d, e, k)
    if cut:
        for c in CUT: d = -smin(-d, cone(P, *c)[0], .005)
    return d
def net(S, cut=False):
    """Naive surface nets: one point in every cell the surface runs through, a square across every edge it cuts."""
    lo = np.min([np.minimum(f[0] - f[1], f[2] - f[3]) for f in S], 0) - .02; hi = np.max([np.maximum(f[0] + f[1], f[2] + f[3]) for f in S], 0) + .02; n = np.ceil((hi - lo) / CELL).astype(int) + 1
    g = [lo[i] + np.arange(n[i]) * CELL for i in range(3)]; D = np.empty(n)
    for i in range(0, n[0], 8): D[i:i + 8] = field(np.stack(np.meshgrid(g[0][i:i + 8], g[1], g[2], indexing='ij'), -1), S, cut)
    I = D < 0; c = n - 1; tot = np.zeros(c); s = np.zeros((*c, 3)); corner = lambda A, o: A[o[0]:o[0] + c[0], o[1]:o[1] + c[1], o[2]:o[2] + c[2]]
    for ax in range(3):
        for u in (0, 1):
            for v in (0, 1):
                o = [0, 0, 0]; o[(ax + 1) % 3] = u; o[(ax + 2) % 3] = v; e = list(o); e[ax] = 1; d0, d1 = corner(D, o), corner(D, e); m = (d0 < 0) != (d1 < 0); t = np.where(m, d0 / np.where(m, d0 - d1, 1), 0)
                q = np.zeros((*c, 3)); q[..., 0], q[..., 1], q[..., 2] = o; q[..., ax] = t; s += q * m[..., None]; tot += m
    on = tot > 0; idx = -np.ones(c, int); idx[on] = np.arange(on.sum()); P = lo + (np.argwhere(on) + s[on] / tot[on][:, None]) * CELL; T = []
    for ax in range(3):
        a, b = (ax + 1) % 3, (ax + 2) % 3; sl = [slice(1, -1)] * 3; sl[ax] = slice(0, -1); sh = list(sl); sh[ax] = slice(1, None); A, C_ = I[tuple(sl)], I[tuple(sh)]; w = np.argwhere(A != C_) + 1; w[:, ax] -= 1; f = A[A != C_]
        def at(da, db): q = w.copy(); q[:, a] -= da; q[:, b] -= db; return idx[q[:, 0], q[:, 1], q[:, 2]]
        q = np.stack([at(1, 1), at(0, 1), at(0, 0), at(1, 0)], 1); q[~f] = q[~f][:, ::-1]; T += [q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
    e = 2e-3; pull = lambda P: np.stack([field(P + d, S, cut) - field(P - d, S, cut) for d in np.eye(3) * e], -1) / (2 * e)
    for _ in range(2): G = pull(P); P = P - np.clip(field(P, S, cut), -CELL, CELL)[:, None] * G / np.maximum((G * G).sum(1), .3)[:, None]
    G = pull(P); return P, G / np.maximum(np.linalg.norm(G, axis=1, keepdims=True), 1e-9), np.concatenate(T)
def weigh(P, S):
    """Every shape pulls on the skin close to it, and hands over from the bone at its one end to the bone at the other."""
    W = np.zeros((len(P), len(B))); near = np.min([cone(P, *f[:4], f[7])[0] for f in S], 0)
    for a, ra, b, rb, ba, bb, k, w in S:
        d, t = cone(P, a, ra, b, rb, w); e = np.exp(-(np.maximum(d - near, 0) / (.006 + k * .22)) ** 1.3) * (ra + rb); t = np.clip((t - .15) / .7, 0, 1); t = t * t * (3 - 2 * t); W[:, ID[ba]] += e * (1 - t); W[:, ID[bb]] += e * t
    W[np.arange(len(P))[:, None], np.argsort(W, 1)[:, :-4]] = 0; return W / W.sum(1, keepdims=True)
def noise(P, f, seed=0):
    r = np.random.default_rng(seed); s = 0
    for i in range(6): k = r.normal(size=3); k *= f * (.7 + .25 * i) / np.linalg.norm(k); s = s + np.sin(P @ k * 6.283 + r.uniform(0, 6.283) + 1.3 * np.sin(P[:, (i + 1) % 3] * f * 4 + i))
    return s / 6
S01 = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def coat(P, N):
    """Brown and black with a dirty white chest, socks and tail end. Linear colours; the fourth number is how long the hair is."""
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]; n = noise(P, 9., 1); n2 = noise(P, 26., 2)
    tan = V(.205, .108, .050); dark = V(.030, .023, .019); white = V(.43, .39, .33); c = np.tile(tan, (len(P), 1)) * (1 + .22 * n[:, None] + .16 * n2[:, None])
    mix = lambda c, k, t: c * (1 - t[:, None]) + k * t[:, None]
    back = S01(.43, .52, y + .035 * n + .012 * n2) * S01(-.27, -.17, z + .02 * n) ; back = np.maximum(back, S01(.30, .36, z + .02 * n) * S01(.56, .50, z)); c = mix(c, dark * (1 + .3 * n2[:, None]), back * .93)
    c = mix(c, dark * 1.3, S01(-.415, -.468, z + .010 * n) * .80); c = mix(c, dark * 1.6, S01(.71, .755, y + .012 * n) * S01(-.42, -.37, z) * (z < -.28) * .55)                     # dark face and crown
    c = mix(c, white, S01(.455, .415, y + .03 * n) * S01(.085, .045, x + .012 * n) * S01(-.13, -.19, z) * (y > .24)); c = mix(c, white * .8, S01(.60, .52, y + .02 * n) * S01(.060, .022, x) * S01(-.225, -.262, z) * (y > .4))
    sock = np.where(z < .05, S01(.115, .085, y + .02 * n * np.sign(P[:, 0]) + .012 * P[:, 0] / .07), S01(.070, .045, y + .015 * n)); c = mix(c, white * .75, sock); c = mix(c, white * .85, S01(.535, .56, z + .008 * n))
    c = mix(c, white * .7, S01(.012, .004, x + .002 * n2) * S01(-.35, -.39, z) * S01(-.462, -.440, z) * (y > .69))                                                                            # a thin blaze
    L = np.full(len(P), .0115) + .0035 * S01(.45, .52, y) * (z > -.2) + .006 * S01(.30, .38, z) + .004 * S01(-.20, -.26, z) * S01(.66, .60, y); L = L * (1 - .55 * S01(.32, .20, y)); L = L * (1 - .68 * S01(-.335, -.40, z)) ; L = L * (1 - .5 * S01(.07, .03, y))
    r = np.linalg.norm(P - V(0, .6865, -.4935), axis=1); nose = S01(.0205, .0170, np.abs(P[:, 0]) * .9 + np.abs(P[:, 1] - .6865) * 1.05) * S01(-.4785, -.4850, z); c = mix(c, V(.010, .009, .009), nose); L = L * (1 - nose)
    eye = np.min([np.linalg.norm(P - V(s * .0345, .7105, -.4055), axis=1) for s in (-1, 1)], 0); rim = S01(.0165, .0125, eye); c = mix(c, V(.008, .007, .006), rim); L = L * (1 - S01(.021, .013, eye))
    pad = S01(-.75, -.93, N[:, 1]) * (y < .013); c = mix(c, V(.018, .016, .016), pad); L = L * (1 - pad); return np.clip(c, 0, 1), np.clip(L, 0, .02)
def flow(P, N):
    """Which way the hair lies: from the nose to the tail and down the legs."""
    z, y = P[:, 2], P[:, 1]; d = np.tile(V(0, -.35, 1), (len(P), 1)); leg = S01(.40, .28, y); d = d * (1 - leg[:, None]) + V(0, -1, .1) * leg[:, None]; t = S01(-.22, -.30, z) * S01(.70, .62, y); d = d * (1 - t[:, None]) + V(0, -.8, .55) * t[:, None]
    d[:, 0] += .30 * noise(P, 7., 5); d -= N * (d * N).sum(1, keepdims=True); return d / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6)
def ear(s, q):
    """A cupped leaf with two sides. The right one gives way half up and hangs over."""
    nu, nv = 17, 11; base = AT['ear' + q]; P = np.zeros((nu, nv, 3)); at = base + V(0, -.012, 0); up = 0.; pts = []; L = .106
    for i in range(nu):
        u = i / (nu - 1); bend = (0. if s < 0 else 2.15 * S01(.34, .80, u)); fwd = np.sin(bend); d = V(s * (.30 + .10 * u), np.cos(bend), -.02 - fwd * .92) ; d /= np.linalg.norm(d); pts.append((at.copy(), d)); at = at + d * L / (nu - 1)
    for i, (p, d) in enumerate(pts):
        u = i / (nu - 1); w = .0370 * (1 - u ** 2.4) ** .8 * (.86 + .30 * np.sin(u * 2.4)) + .0012; side = V(.80, -s * .25, s * .0) ; side = side - d * (side @ d); side /= np.linalg.norm(side); out = np.cross(side, d); out *= -np.sign(out @ V(0, -abs(d[2]) if False else 0, 1) + 1e-6)   # towards the front
        for j in range(nv): v = j / (nv - 1) * 2 - 1; P[i, j] = p + side * v * w - out * (.017 * (1 - v * v) * (1 - .55 * u) - .010)
    G = np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)); G /= np.maximum(np.linalg.norm(G, axis=2, keepdims=True), 1e-9)
    if G[3, nv // 2, 2] > 0: G = -G                                                                                                                                                    # G looks out of the cup, to the front
    fr, bk = P + G * .0012, P - G * .0022; T = []; ix = lambda i, j: i * nv + j
    for i in range(nu - 1):
        for j in range(nv - 1): T += [(ix(i, j), ix(i, j + 1), ix(i + 1, j + 1)), (ix(i, j), ix(i + 1, j + 1), ix(i + 1, j))]
    T = np.array(T); n = nu * nv; rim = [ix(i, 0) for i in range(nu)] + [ix(nu - 1, j) for j in range(1, nv)] + [ix(i, nv - 1) for i in range(nu - 2, -1, -1)]; R = []
    for a, b in zip(rim, rim[1:]): R += [(a, b, b + n), (a, b + n, a + n)]
    U = np.repeat(np.arange(nu) / (nu - 1), nv); t = S01(.30, .60, U); W = np.zeros((2 * n, len(B))); W[:, ID['ear' + q]] = np.tile(1 - t, 2); W[:, ID['tip' + q]] = np.tile(t, 2); hd = S01(.14, .0, np.tile(U, 2)); W *= (1 - hd)[:, None]; W[:, ID['head']] += hd
    edge = np.abs(np.tile(np.arange(nv), nu) / (nv - 1) * 2 - 1); Cf = V(.150, .075, .060) * (1 - .55 * S01(.45, 1, edge))[:, None] + V(.02, .016, .014) * S01(.45, 1, edge)[:, None]; Cb = V(.050, .034, .024) * np.ones((n, 1)); fl = np.zeros((2 * n, 3)); fl[:] = V(s * .3, 1, 0)
    Lh = np.concatenate([.0035 * S01(.5, 1, edge) + .0015, np.full(n, .0050)]); return np.concatenate([fr, bk]).reshape(-1, 3) if False else np.concatenate([fr.reshape(-1, 3), bk.reshape(-1, 3)]), np.concatenate([G.reshape(-1, 3), -G.reshape(-1, 3)]), np.concatenate([T, T + n, np.array(R)]), W, np.concatenate([Cf, Cb]), Lh, fl
def ball(c, r, n=14):
    a, b = np.meshgrid(np.linspace(0, np.pi, n), np.linspace(0, 2 * np.pi, 2 * n), indexing='ij'); N = np.stack([np.sin(a) * np.cos(b), np.cos(a), np.sin(a) * np.sin(b)], -1).reshape(-1, 3); T = []; w = 2 * n
    for i in range(n - 1):
        for j in range(w - 1): T += [(i * w + j, i * w + j + 1, (i + 1) * w + j + 1), (i * w + j, (i + 1) * w + j + 1, (i + 1) * w + j)]
    return c + N * r, N, np.array(T)
def one(n, bone): W = np.zeros((n, len(B))); W[:, ID[bone]] = 1; return W
def facing(P, N, T):
    t = T.copy(); f = np.cross(P[t[:, 1]] - P[t[:, 0]], P[t[:, 2]] - P[t[:, 0]]); ok = np.linalg.norm(f, axis=1) > 1e-12; t, f = t[ok], f[ok]; bad = (f * N[t].sum(1)).sum(1) < 0; t[bad] = t[bad][:, [0, 2, 1]]; return t


surf = {}
def add(name, P, N, T, W, C=None, L=None, D=None):
    n = len(P); surf.setdefault(name, []).append((P, N, facing(P, N, T), W, np.ones((n, 3)) * .5 if C is None else C, np.zeros(n) if L is None else L, np.tile(V(0, 0, 1), (n, 1)) if D is None else D))
for S, cut in ((F, True), (JAW, False)):
    P, N, T = net(S, cut); C, L = coat(P, N)
    if not cut: up = S01(.35, .75, N[:, 1]); C = C * (1 - up[:, None]) + V(.045, .014, .013) * up[:, None]; L = L * (1 - up) * .7
    else: roof = S01(-.70, -.95, N[:, 1]) * (P[:, 2] < -.375) * (P[:, 1] < .665) * (P[:, 1] > .62); C = C * (1 - roof[:, None]) + V(.045, .014, .013) * roof[:, None]; L = L * (1 - roof)
    add('fur', P, N, T, weigh(P, S), C, L, flow(P, N))
for s, q in ((-1, 'L'), (1, 'R')):
    P, N, T, W, C, L, D = ear(s, q); add('fur', P, N, T, W, C, L, D)
    P, N, T = ball(V(s * .0318, .7100, -.4015), .0112); add('eye', P, N, T, one(len(P), 'head'), np.tile(V(.5 + .5 * s, 0, 0), (len(P), 1)))
    for z, r, h in ((-.4655, .0030, .0125), (-.4745, .0017, .0060), (-.448, .0024, .0065)):                                                             # teeth, above and below
        for up in (0, 1):
            zz = z + (.007 if up else 0); xx = (.0125 if z > -.47 else .006) - (.0015 if up else 0); a = np.linspace(0, 2 * np.pi, 9); y0 = .656 if up else .664; tip = y0 + (h * .9 if up else -h * .8); R = np.stack([np.cos(a), 0 * a, np.sin(a)], 1)
            P = np.concatenate([V(s * xx, y0, zz) + R * r, np.tile(V(s * xx, tip, zz), (9, 1))]); N = np.concatenate([R, R]); add('tooth', P, N, np.array([(i, i + 1, 9 + i) for i in range(8)]), one(18, 'jaw' if up else 'head'))
# the tongue lies in the lower jaw
nu, nv = 14, 9; P = np.zeros((nu, nv, 3))
for i in range(nu):
    u = i / (nu - 1); w = .0125 * (1 - max(0, (u - .72) / .28) ** 2.2 * .75)
    for j in range(nv): v = j / (nv - 1) * 2 - 1; P[i, j] = V(v * w, .6605 - .0030 * (1 - v * v) + .0020 * abs(v) + .002 * np.sin(u * 3), -.362 - u * .096)
G = np.tile(V(0, 1, 0), (nu * nv, 1)); T = np.array([t for i in range(nu - 1) for j in range(nv - 1) for t in ((i * nv + j, i * nv + j + 1, (i + 1) * nv + j + 1), (i * nv + j, (i + 1) * nv + j + 1, (i + 1) * nv + j))]); Q = P.reshape(-1, 3)
add('tongue', Q, G, T, one(len(Q), 'jaw')); add('tongue', Q - V(0, .004, 0), -G, T, one(len(Q), 'jaw'))
# the collar round the neck, and its tag
ax = V(0, .612, -.278) - V(0, .505, -.190); ax /= np.linalg.norm(ax); mid = V(0, .505, -.190) + ax * .078; e1 = V(1, 0, 0); e2 = np.cross(ax, e1); a = np.linspace(0, 2 * np.pi, 49); rad = []
for t in a:
    d = e1 * np.cos(t) + e2 * np.sin(t); r = np.linspace(.02, .16, 200); f = field(mid + r[:, None] * d, F); rad.append(r[np.argmax(f > 0)] + .0075)
rad = np.array(rad); ring = (np.cos(a)[:, None] * e1 + np.sin(a)[:, None] * e2); P = []; N = []
for off, dr, nn in ((-.0115, 0, 0), (-.0115, .0035, 1), (.0115, .0035, 1), (.0115, 0, 0)): P.append(mid + ax * off + ring * (rad + dr)[:, None]); N.append(ring + (0 if nn else np.sign(off) * ax * 2))
P = np.concatenate(P); N = np.concatenate(N); N /= np.linalg.norm(N, axis=1, keepdims=True); T = np.array([t for k in range(3) for i in range(48) for t in ((k * 49 + i, k * 49 + i + 1, k * 49 + 50 + i), (k * 49 + i, k * 49 + 50 + i, k * 49 + 49 + i))]); add('collar', P, N, T, one(len(P), 'neck'))
low = P[49:98][np.argmin(P[49:98, 1] + P[49:98, 2] * .8)]; P, N, T = ball(low + V(0, -.017, -.004), 1., 12); P = low + V(0, -.017, -.004) + N * V(.0135, .0135, .0016); N = N * V(.1, .1, 1); N /= np.linalg.norm(N, axis=1, keepdims=True); add('tag', P, N, T, one(len(P), 'neck'))

# the whole head a little bigger, ears, teeth and all
BIG = .10; piv = AT['head'].copy(); HEAD = [ID[n] for n in ('head', 'jaw', 'earL', 'tipL', 'earR', 'tipR')]
for m in surf: surf[m] = [(P + (P - piv) * BIG * W[:, HEAD].sum(1, keepdims=True), N, T, W, C, L, D) for P, N, T, W, C, L, D in surf[m]]
for i in HEAD: B[i] = (B[i][0], B[i][1], B[i][2] + (B[i][2] - piv) * BIG); AT[B[i][0]] = B[i][2]


def glb(path):
    buf = bytearray(); bv, acc, mats, meshes, nodes = [], [], [], [], []
    def put(a, typ, ct, tgt=None, mm=False):
        while len(buf) % 4: buf.append(0)
        bv.append(dict(buffer=0, byteOffset=len(buf), byteLength=a.nbytes, **({'target': tgt} if tgt else {}))); buf.extend(a.tobytes()); d = dict(bufferView=len(bv) - 1, componentType=ct, count=a.size if typ == 'SCALAR' else len(a), type=typ)
        if mm: d['min'] = a.min(0).tolist(); d['max'] = a.max(0).tolist()
        acc.append(d); return len(acc) - 1
    kids = {b[0]: [ID[c[0]] for c in B if c[1] == b[0]] for b in B}
    for n, p, at in B: nodes.append(dict(name=n, translation=[float(v) for v in (at - (AT[p] if p else 0))], **({'children': kids[n]} if kids[n] else {})))
    for mname, names in (('dog', ('fur', 'eye', 'tongue', 'tooth')), ('collar', ('collar', 'tag'))):
        pr = []
        for m in names:
            off = 0; Ps, Ns, Ts, Ws, Cs, Ls, Ds = [], [], [], [], [], [], []
            for P, N, T, W, C, L, D in surf[m]: Ps.append(P); Ns.append(N); Ts.append(T + off); Ws.append(W); Cs.append(C); Ls.append(L); Ds.append(D); off += len(P)
            P = np.concatenate(Ps).astype('<f4'); N = np.concatenate(Ns).astype('<f4'); T = np.concatenate(Ts); W = np.concatenate(Ws); C = np.concatenate(Cs); L = np.concatenate(Ls); D = np.concatenate(Ds); J = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, J, 1); w = (w / w.sum(1, keepdims=True)).astype('<f4'); J[w == 0] = 0
            D = D - N * (D * N).sum(1, keepdims=True); D /= np.maximum(np.linalg.norm(D, axis=1, keepdims=True), 1e-6); col = np.concatenate([np.sqrt(np.clip(C, 0, 1)), L[:, None] / .02], 1)  # the root of the colour keeps the dark ones fine
            mats.append(m)
            pr.append(dict(material=len(mats) - 1, indices=put(T.reshape(-1).astype('<u4'), 'SCALAR', 5125, 34963), attributes=dict(POSITION=put(P, 'VEC3', 5126, 34962, True), NORMAL=put(N, 'VEC3', 5126, 34962), TANGENT=put(np.concatenate([D, np.ones((len(D), 1))], 1).astype('<f4'), 'VEC4', 5126, 34962), TEXCOORD_0=put(P[:, :2].copy(), 'VEC2', 5126, 34962), TEXCOORD_1=put(np.stack([P[:, 2], 0 * P[:, 2]], 1), 'VEC2', 5126, 34962),
                      COLOR_0=put(col.astype('<f4'), 'VEC4', 5126, 34962), JOINTS_0=put(J.astype('<u2'), 'VEC4', 5123, 34962), WEIGHTS_0=put(w, 'VEC4', 5126, 34962)))); print(m, len(P), 'points', len(T), 'triangles')
        meshes.append(dict(name=mname, primitives=pr)); nodes.append(dict(name=mname, mesh=len(meshes) - 1, skin=0))
    ibm = np.tile(np.eye(4), (len(B), 1, 1)); ibm[:, 3, :3] = [-b[2] for b in B]; k = put(ibm.astype('<f4').reshape(-1, 16), 'MAT4', 5126)
    while len(buf) % 4: buf.append(0)
    g = dict(asset=dict(version='2.0', generator='dead-hook build-dog'), scene=0, scenes=[dict(nodes=[0, len(B), len(B) + 1])], nodes=nodes, meshes=meshes, materials=[dict(name=m, pbrMetallicRoughness=dict(roughnessFactor=.6, metallicFactor=0)) for m in mats], skins=[dict(joints=list(range(len(B))), skeleton=0, inverseBindMatrices=k)], buffers=[dict(byteLength=len(buf))], bufferViews=bv, accessors=acc)
    j = json.dumps(g).encode(); j += b' ' * (-len(j) % 4); open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(buf)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(buf), b'BIN\0') + bytes(buf))
glb(f'{OUT}/dog.glb'); json.dump({b[0]: [round(float(v), 4) for v in b[2]] for b in B}, open(f'{OUT}/dog.json', 'w'), indent=0)

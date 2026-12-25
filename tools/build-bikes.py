"""Generates the five motorcycles as GLB files plus bikes.json (axles, grips, pegs, seats, lamps, the pieces that come off). Run from the project root.
Bike space: +X right, +Y up, front faces -Z, origin on the ground at the middle of the wheelbase. All makes are invented."""
import numpy as np, json, os, sys, importlib.util
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sp = importlib.util.spec_from_file_location('cars', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'build-cars.py')); cars = importlib.util.module_from_spec(sp); sp.loader.exec_module(cars)
Mesh, write_glb, rx = cars.Mesh, cars.write_glb, cars.rx
OUT = 'assets/cars'
def rz(a): c, s = np.cos(a), np.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1.]])
def ry(a): c, s = np.cos(a), np.sin(a); return np.array([[c, 0, s], [0, 1., 0], [-s, 0, c]])
AXY = np.array([[0, -1., 0], [1, 0, 0], [0, 0, 1]])  # lathe axis x -> y
AXZ = np.array([[0, 0, 1.], [0, 1, 0], [-1, 0, 0]])  # lathe axis x -> -z
def merge(dst, src, R=np.eye(3), t=(0, 0, 0)):
    for q, (P, N, U, I, _) in src.p.items():
        dst.add(q, np.concatenate(P) @ R.T + np.array(t), np.concatenate(N) @ R.T, np.concatenate(U), np.concatenate(I))
def turned(dst, mat, prof, seg, R, t): m = Mesh(); m.lathe(mat, prof, seg); merge(dst, m, R, t)
def spline(S, n):
    """Catmull-Rom through the rows of S, n points for each span."""
    S = np.asarray(S, float); P = np.vstack([2 * S[0] - S[1], S, 2 * S[-1] - S[-2]]); out = []
    for i in range(1, len(P) - 2):
        a, b, c, d = P[i - 1:i + 3]
        for t in np.linspace(0, 1, n, endpoint=False): out.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3))
    out.append(S[-1]); return np.array(out)
def outward(G, C):
    du = np.gradient(G, axis=0); dv = np.gradient(G, axis=1); N = np.cross(du, dv); l = np.linalg.norm(N, axis=2, keepdims=True); N = N / np.maximum(l, 1e-9)
    if ((G - C) * N).sum() < 0: N = -N
    # the poles, where the rows run together
    for i in (0, -1):
        if np.ptp(G[i], axis=0).max() < 1e-3: n = N[1 if i == 0 else -2].mean(0); N[i] = n / max(np.linalg.norm(n), 1e-9)
    return N
def loft(m, mat, S, n=7, seg=30, caps=(True, True), R=None, t=(0, 0, 0)):
    """S: rows (z, y, half width, up, down, squareness 2=round). Closed at the ends with a soft dome."""
    S = [list(q) + [2.4] * (6 - len(q)) for q in S]; Q = spline(S, n); Q[:, 2:5] = np.maximum(Q[:, 2:5], .001)
    def dome(q, d):  # rounds an end off
        w = min(q[2], (q[3] + q[4]) * .5) * .45; o = []
        for a in np.linspace(np.pi / 2, 0, 6)[:-1] if d < 0 else np.linspace(0, np.pi / 2, 6)[1:]: k = np.cos(a); e = q.copy(); e[0] += d * np.sin(a) * w; e[2:5] = np.maximum(q[2:5] * k, .0005); o.append(e)
        return np.array(o)
    P = [Q]
    if caps[0]: P.insert(0, dome(Q[0], -1.))
    if caps[1]: P.append(dome(Q[-1], 1.))
    Q = np.vstack(P); a = np.linspace(0, 2 * np.pi, seg + 1); G = np.zeros((len(Q), seg + 1, 3)); c, s = np.cos(a), np.sin(a)
    for i, q in enumerate(Q):
        e = 2. / q[5]; G[i, :, 0] = q[2] * np.sign(c) * np.abs(c)**e; G[i, :, 1] = q[1] + np.where(s > 0, q[3], q[4]) * np.sign(s) * np.abs(s)**e; G[i, :, 2] = q[0]
    C = np.zeros_like(G); C[..., 1] = Q[:, 1:2]; C[..., 2] = Q[:, 0:1]; N = outward(G, C)
    if R is not None: G = G @ R.T; N = N @ R.T
    m.grid(mat, G + np.array(t), None, None, False, N)
def fender(m, mat, zc, yc, r, w, a0, a1, drop=.05, n=30, k=11, flat=2.6):
    """A mudguard round a wheel: angles from straight up, positive towards the back. A skin with an inside."""
    A = np.radians(np.linspace(a0, a1, n)); V = np.linspace(-1, 1, k); end = np.clip(np.minimum(np.arange(n), np.arange(n)[::-1]) / 3., 0, 1)**.5
    for inner in (0, 1):
        G = np.zeros((n, k, 3)); r_ = r - .004 * inner
        for i, a in enumerate(A):
            ww = w * (.72 + .28 * end[i]) - .003 * inner; d = drop * np.abs(V)**flat; G[i, :, 0] = ww * V; G[i, :, 1] = yc + (r_ - d) * np.cos(a); G[i, :, 2] = zc + (r_ - d) * np.sin(a)
        C = np.zeros_like(G); C[..., 1] = yc; C[..., 2] = zc; N = outward(G, C); m.grid(mat if not inner else 'under', G, None, None, False, -N if inner else N)
def wheel(R, w, rr, hub, disc=.0, white=False):
    """A motorcycle wheel, the same from both sides. w: half width of the tyre, rr: radius of the rim."""
    t = Mesh(); s = R - rr
    prof = [(-w * .62, rr), (-w * .86, rr + s * .22), (-w, rr + s * .55), (-w * .90, R - s * .22), (-w * .62, R - s * .06), (-w * .3, R - .001), (0, R), (w * .3, R - .001), (w * .62, R - s * .06), (w * .90, R - s * .22), (w, rr + s * .55), (w * .86, rr + s * .22), (w * .62, rr)]
    t.lathe('tire', prof, 44, flip=True)
    if white:
        for q in (-1, 1): t.lathe('whitewall', [(q * (w + .001), rr + s * .60), (q * (w * .97 + .002), rr + s * .40), (q * (w * .88 + .002), rr + s * .24)], 44, flip=q > 0)
    t.lathe('rim' if hub != 'wire' else 'chrome', [(-w * .62, rr), (-w * .66, rr + .006), (-w * .60, rr - .010), (-w * .30, rr - .022), (w * .30, rr - .022), (w * .60, rr - .010), (w * .66, rr + .006), (w * .62, rr)], 44, flip=False)
    ring = lambda n: [q / n * 2 * np.pi for q in range(n)]; h = min(w * 1.1, .055)
    t.lathe('rim', [(-h, .001), (-h, .030), (-h * .8, .042), (h * .8, .042), (h, .030), (h, .001)], 24, flip=True)
    if hub == 'wire':
        for i, g in enumerate(ring(36)):
            q = 1 if i % 2 else -1; o = (.28 if i % 4 < 2 else -.28); a = np.array([q * h * .75, np.cos(g + o) * .038, np.sin(g + o) * .038]); b = np.array([q * w * .12, np.cos(g) * (rr - .020), np.sin(g) * (rr - .020)]); t.tube('chrome', [a, b], .0017, 5)
    elif hub == 'star':
        for g in ring(5):
            t.rbox('rim', (0, np.cos(g) * rr * .52, np.sin(g) * rr * .52), (.030, rr * .92, .036), .010, rx(g), 3)
            t.rbox('rim', (0, np.cos(g + .16) * rr * .72, np.sin(g + .16) * rr * .72), (.022, rr * .52, .020), .006, rx(g + .30), 2)
    elif hub == 'cast':
        for g in ring(10): t.rbox('rim', (0, np.cos(g) * rr * .52, np.sin(g) * rr * .52), (.028, rr * .92, .020), .006, rx(g + (.12 if int(round(g / (np.pi / 5))) % 2 else -.12)), 2)
    else:  # a pressed steel disc
        for q in (-1, 1):
            t.lathe('rim', [(q * w * .25, rr - .018), (q * w * .10, rr * .82), (q * w * .42, rr * .62), (q * w * .50, rr * .36), (q * w * .38, .001)], 36, flip=q > 0)
            for g in ring(8): t.rbox('under', (q * w * .22, np.cos(g) * rr * .76, np.sin(g) * rr * .76), (.010, .016, .026), .005, rx(g), 2)
            for g in ring(5): t.rbox('chrome', (q * w * .52, np.cos(g) * rr * .22, np.sin(g) * rr * .22), (.010, .013, .013), .003, rx(g), 2)
    if disc:
        for q in (-1, 1): t.lathe('steel', [(q * (h + .004), disc * .52), (q * (h + .006), disc * .50), (q * (h + .008), disc * .52)], 30); t.lathe('chrome', [(q * (h + .010), disc), (q * (h + .010), disc * .58), (q * (h + .005), disc * .58), (q * (h + .005), disc), (q * (h + .010), disc)], 40, flip=q > 0)
    return t
def cylinder(m, c, tilt, r, h, fins, mat='rim', head='chrome', wide=1.):
    """One finned cylinder standing on the crankcase, leaning by tilt (positive: to the back)."""
    R = rx(tilt); up = R @ np.array([0, 1., 0]); c = np.array(c, float)
    m.tube('steel', [c, c + up * h], r * .72, 14)
    for i in range(fins):
        y = h * (i + .6) / fins; big = 1. + .10 * np.sin(np.pi * (i + .5) / fins); m.rbox(mat if i % 1 == 0 else head, tuple(c + up * y), (r * 2 * big * wide, h / fins * .34, r * 2 * big), .003, R, 2)
    m.rbox(head, tuple(c + up * (h + .022)), (r * 1.55 * wide, .050, r * 1.75), .020, R, 4)
    return c + up * h, up, R
def lamp(m, at, r, depth=.09, mat='chrome'):
    """A round headlight in its bowl, looking forward."""
    x, y, z = at; turned(m, mat, [(-depth * 1.25, .001), (-depth * 1.15, r * .45), (-depth * .7, r * .86), (0, r * 1.06), (.012, r * 1.08), (.016, r * .98), (.010, r * .95)], 32, AXZ, at); m.disc('lamp_head', (x, y, z - .006), r * .96, .018)
    turned(m, 'reflector', [(-.030, .001), (-.022, r * .5), (.004, r * .95)], 26, AXZ, at)
def blinker(m, at, s, back=False): x, y, z = at; m.tube('steel', [(x - s * .075, y, z), (x, y, z)], .006, 6); R = ry(np.pi) if back else np.eye(3); t = Mesh(); t.disc('lamp_turn', (0, 0, -.012), .024, .016, 16); merge(m, t, R, at); m.rbox('steel', at, (.050, .050, .030), .014, None, 3)
def mirror(m, foot, at, w, h, mat='chrome'): m.tube(mat, [foot, ((foot[0] + at[0]) / 2 + (at[0] - foot[0]) * .1, (foot[1] + at[1]) / 2, foot[2] + (at[2] - foot[2]) * .2), at], .0055, 8); m.rbox(mat, at, (w, h, .022), .010, None, 4); m.rbox('mirror', (at[0], at[1], at[2] + .0115), (w - .014, h - .014, .003), .0012, None, 2)
def plate(m, at, tilt=0.): P = np.array([[[-.089, -.05, 0], [-.089, .05, 0]], [[.089, -.05, 0], [.089, .05, 0]]]) @ rx(tilt).T + np.array(at); m.grid('plate', P, np.array([[[0, 1.], [0, 0]], [[1, 1], [1, 0]]]), None, False, np.tile(rx(tilt) @ np.array([0, 0, 1.]), (2, 2, 1))); m.rbox('steel', tuple(np.array(at) - rx(tilt) @ np.array([0, 0, .004])), (.184, .106, .005), .002, rx(tilt), 2)
def grips(m, L, r=.0155):
    for s in (1, -1):
        a, b = np.array(L[0]) * [s, 1, 1], np.array(L[1]) * [s, 1, 1]; m.tube('rubber', [a, b], r, 12); d = (b - a) / np.linalg.norm(b - a); m.tube('chrome', [b, b + d * .012], r * 1.12, 12)
        q = a + (b - a) * .1; m.rbox('steel', tuple(q - d * .035), (.055, .036, .040), .010); m.tube('chrome', [q + [0, 0, -.022], q + d * .05 + [0, -.004, -.062], q + d * .15 + [0, -.012, -.055]], .0052, 7)  # the lever before it
def clocks(m, at, tilt, n=2, r=.040):
    for i in range(n):
        x = (i - (n - 1) / 2) * r * 2.25; R = rx(tilt); c = np.array(at) + [x, 0, 0]; turned(m, 'chrome', [(-.045, r * .5), (-.030, r * .95), (.004, r * 1.05), (.010, r * .98), (.006, r * .92)], 24, R @ AXY, c); q = np.array([[[-r * .7, 0, r * .7], [-r * .7, 0, -r * .7]], [[r * .7, 0, r * .7], [r * .7, 0, -r * .7]]]) @ R.T + c + R @ np.array([0, .004, 0]); m.grid('gauges', q, np.array([[[.5 * i, 1.], [.5 * i, 0]], [[.5 * i + .5, 1], [.5 * i + .5, 0]]]), None, False, np.tile(R @ np.array([0, 1., 0]), (2, 2, 1))); turned(m, 'steel', [(.002, .001), (.002, r * .93)], 24, R @ AXY, c)
KINDS = dict(
    scooter=dict(wb=1.24, R=.222, w=.050, rr=.142, hub='disc', rake=.44, head=.80, L=1.74, seat=(.77, .16), seat2=(.79, .44), bar=(.30, .985, .02), peg=(.13, .305, -.17), peg2=(.22, .33, .30)),
    courier=dict(wb=1.32, R=.302, w=.046, rr=.225, hub='wire', rake=.46, head=.84, L=2.02, seat=(.80, .14), seat2=(.81, .42), bar=(.36, 1.045, .06), peg=(.25, .37, .06), peg2=(.23, .43, .42)),
    cruiser=dict(wb=1.66, R=.318, w=.066, rr=.205, hub='wire', rake=.56, head=.84, L=2.38, seat=(.69, .34), seat2=(.80, .70), bar=(.41, 1.04, .02), peg=(.27, .33, -.33), peg2=(.25, .38, .42), white=True),
    sport=dict(wb=1.41, R=.305, w=.070, rr=.216, hub='star', rake=.42, head=.84, L=2.06, seat=(.80, .20), seat2=(.91, .52), bar=(.30, .895, -.10), peg=(.24, .41, .26), peg2=(.22, .52, .44), disc=.150),
    policebike=dict(wb=1.62, R=.318, w=.064, rr=.208, hub='cast', rake=.52, head=.86, L=2.36, seat=(.75, .28), seat2=(.80, .66), bar=(.39, 1.075, .06), peg=(.27, .34, -.18), peg2=(.25, .39, .42), disc=.145))
def build(k):
    c = KINDS[k]; wb, R, rake = c['wb'], c['R'], c['rake']; zf, zr = -wb / 2, wb / 2; H = c['head']; hz = zf + (H - R) * np.tan(rake); head = np.array([0, H, hz]); ax = np.array([0, np.cos(rake), np.sin(rake)])  # up the steering axis
    line = lambda y: np.array([0, y, zf + (y - R) * np.tan(rake)])
    f, m = Mesh(), Mesh(); parts = {q: Mesh() for q in ('tank', 'saddle', 'exhaust', 'fender_b', 'lamp', 'extra', 'fairing', 'engine')}; T, S, E, FB, LB, X, F, G = (parts[q] for q in ('tank', 'saddle', 'exhaust', 'fender_b', 'lamp', 'extra', 'fairing', 'engine')); lamps = dict(head=[], tail=[]); W = c['w']
    legs = .085 if k in ('scooter', 'courier') else .105; bx, by, bz = c['bar']; r = .0215 if k != 'courier' else .017
    def fork(top, low='rim', boots=False):
        for s in (1, -1):
            a = line(R) + [s * legs, 0, 0]; b = line(top) + [s * legs, 0, 0]; mid = a + (b - a) * .45; f.tube('chrome', [mid, b], r, 14); f.tube(low, [a - ax * .035, mid], r * 1.42, 14)
            if boots:
                for i in range(7): f.tube('rubber', [mid + (b - a) * (.01 + .030 * i), mid + (b - a) * (.026 + .030 * i)], r * 1.55 - .001 * i, 12)
            f.tube('chrome', [a + [s * -.05, 0, 0], a + [s * .035, 0, 0]], .012, 10)
        for y in (H - .06, min(top - .02, H + .10)): q = line(y); f.rbox('steel', tuple(q), (legs * 2 + .075, .034, .070), .012, rx(rake), 3)
        f.tube('steel', [line(H - .07), line(H + .11)], .024, 12)
    def tail(at, w=.09, h=.05): LB.rbox('chrome' if k in ('cruiser', 'policebike') else 'steel', at, (w + .016, h + .016, .030), .010, None, 3); LB.rbox('lamp_tail', (at[0], at[1], at[2] + .012), (w, h, .030), .012, None, 4); lamps['tail'].append([at[0], at[1], at[2] + .04])
    if k == 'scooter':
        fork(.62); f.rbox('steel', tuple(line(.40)), (.20, .05, .07), .02, rx(rake)); fender(f, 'paint', zf, R, R + .055, .080, -72, 52, .07)
        f.tube('steel', [line(.44), line(.93)], .024, 12); loft(f, 'paint', [(hz - .105, .945, .062, .062, .06, 2.2), (hz - .05, .955, .12, .055, .055, 2.4), (hz + .03, .965, .105, .045, .045, 2.6), (hz + .085, .965, .08, .035, .035, 2.4)], 6)
        lamp(f, (0, .945, hz - .135), .062, .05); lamps['head'].append([0, .945, hz - .16]); clocks(f, (0, 1.012, hz + .03), .35, 1, .044)
        f.tube('chrome', [(-bx, by, bz), (-.10, .965, hz + .02), (.10, .965, hz + .02), (bx, by, bz)], .012, 10); grips(f, ((bx - .115, by - .008, bz - .004), (bx, by, bz)))
        for s in (1, -1): mirror(f, (s * .17, .99, hz + .03), (s * .30, 1.19, hz + .04), .11, .085)
        # leg shield, floor, tunnel, the hips over the engine
        for inner in (0, 1):
            V = np.linspace(-1, 1, 17); Y = np.linspace(.29, .90, 16); GG = np.zeros((16, 17, 3))
            for i, y in enumerate(Y): t = (y - .29) / .61; w_ = .245 * (1 - .52 * t**2.6); b = line(y); GG[i, :, 0] = V * w_; GG[i, :, 1] = y; GG[i, :, 2] = min(b[2] + .055, zf + .36) + .055 * np.abs(V)**2 * (1 - .4 * t) + .012 * inner
            m.grid('paint', GG, None, None, False, outward(GG, np.array([0, .6, 5. if not inner else -5.]) * np.ones_like(GG)))
        y0 = .255; m.rbox('paint', (0, y0, -.16), (.37, .055, .46), .022, None, 4); m.rbox('rubber', (0, y0 + .030, -.16), (.31, .008, .40), .003)
        for x in np.linspace(-.13, .13, 7): m.rbox('rubber', (x, y0 + .036, -.16), (.012, .008, .38), .003, None, 2)
        m.rbox('chrome', (0, y0 + .005, -.395), (.375, .02, .012), .004, None, 2)
        loft(T, 'paint', [(.03, .47, .13, .20, .20, 3.), (.14, .50, .165, .20, .22, 2.8), (.32, .50, .175, .205, .21, 2.6), (.52, .52, .160, .185, .17, 2.4), (.70, .56, .115, .12, .10, 2.3), (.82, .59, .060, .06, .05, 2.2)], 7)
        for s in (1, -1):
            loft(T, 'paint', [(.17, .43, .015, .06, .07, 2.2), (.28, .43, .050, .115, .12, 2.2), (.42, .44, .060, .125, .13, 2.2), (.58, .47, .045, .10, .10, 2.2), (.70, .50, .015, .05, .05, 2.2)], 6, 24, t=(s * .165, 0, 0)); T.rbox('chrome', (s * .226, .47, .42), (.006, .012, .26), .003, None, 2)
            for i in range(5): T.rbox('under', (s * .221, .39 - .018 * i, .44), (.012, .007, .13), .003, None, 2)
        loft(S, 'seat', [(-.02, .735, .115, .035, .035, 2.8), (.14, .742, .150, .050, .035, 2.8), (.30, .745, .150, .050, .035, 2.8), (.42, .770, .145, .055, .040, 2.8), (.58, .775, .120, .050, .035, 2.6)], 7); S.tube('trim', [(s_, .712, z_) for s_, z_ in ((-.112, -.02), (-.15, .14), (-.15, .42), (-.115, .60), (.115, .60), (.15, .42), (.15, .14), (.112, -.02))], .007, 6)
        S.tube('chrome', [(-.10, .72, .56), (-.10, .79, .70), (.10, .79, .70), (.10, .72, .56)], .010, 8)
        G.rbox('steel', (-.055, .27, .42), (.12, .18, .46), .05, None, 4); G.rbox('rim', (-.125, .27, .40), (.03, .13, .36), .012); G.tube('steel', [(-.06, R, zr - .10), (-.06, R, zr)], .055, 12); m.tube('steel', [(.10, R + .01, zr - .02), (.11, .55, zr - .10)], .019, 10)
        E.tube('steel', [(.04, .20, .28), (.12, .17, .38), (.125, .18, .50)], .016, 10); turned(E, 'steel', [(-.17, .001), (-.17, .040), (-.13, .055), (.12, .055), (.16, .040), (.16, .001)], 20, ry(np.pi / 2) @ np.eye(3), (.125, .20, .60)); E.tube('chrome', [(.125, .19, .75), (.125, .185, .82)], .014, 10, mouth=True)
        tail((0, .60, .845), .085, .055); plate(LB, (0, .475, .870), -.12); LB.rbox('steel', (0, .53, .845), (.05, .10, .02), .006)
        for s in (1, -1): blinker(LB, (s * .13, .60, .77), s, True); blinker(m, (s * .175, .74, zf + .27), s)
        m.tube('steel', [(-.06, .22, .10), (-.17, .02, .16)], .010, 8); m.rbox('steel', (-.18, .012, .165), (.05, .012, .04), .004)
    elif k == 'courier':
        fork(H + .13, 'rim', True); fender(f, 'chrome', zf, R, R + .035, .056, -52, 95, .035)
        for s in (1, -1): f.tube('chrome', [(s * .058, R + .32, zf + .10), (s * .075, R, zf)], .005, 6); blinker(f, (s * .135, .80, hz - .055), s)
        lamp(f, (0, .855, hz - .135), .080, .10); lamps['head'].append([0, .855, hz - .15]); clocks(f, (0, 1.00, hz + .005), .45, 2, .036)
        f.tube('chrome', [(-bx, by, bz), (-.20, by + .012, hz + .05), (-.10, by - .05, hz + .04), (.10, by - .05, hz + .04), (.20, by + .012, hz + .05), (bx, by, bz)], .011, 10); grips(f, ((bx - .12, by, bz - .012), (bx, by, bz)))
        for s in (1, -1): mirror(f, (s * .20, by, hz + .04), (s * .32, 1.25, hz + .05), .105, .075)
        b0 = np.array([0, .335, -.14]); st = lambda *q: m.tube('steel', q, .0165, 10)
        st(line(H - .05), (0, .60, -.30), (0, .36, -.20), b0); st(line(H + .05), (0, .755, -.10), (0, .73, .18))
        for s in (1, -1): st((0, .735, .02), (s * .09, .70, .22), (s * .09, .72, .74)); st((s * .06, .33, .12), (s * .085, .52, .20), (s * .09, .70, .22)); st((0, .335, -.14), (s * .07, .32, 0.), (s * .06, .33, .14)); m.tube('steel', [(s * .075, .345, .14), (s * .085, R, zr)], .016, 10); m.tube('chrome', [(s * .115, R + .06, zr - .02), (s * .105, .69, .52)], .013, 10); [m.tube('chrome', [(s * (.115 - .010 * q), R + .10 + .27 * q, zr - .03 - .11 * q), (s * (.115 - .010 * q), R + .115 + .27 * q, zr - .034 - .11 * q)], .025, 10) for q in np.linspace(.05, .95, 11)]
        loft(T, 'paint', [(-.31, .815, .075, .075, .055, 2.5), (-.20, .83, .125, .085, .075, 2.4), (-.04, .825, .130, .075, .070, 2.4), (.08, .80, .085, .045, .050, 2.4)], 7); turned(T, 'chrome', [(-.004, .028), (.008, .028), (.014, .020), (.016, .001)], 20, rx(-.03) @ AXY, (0, .912, -.17))
        for s in (1, -1): T.rbox('rubber', (s * .124, .815, -.02), (.014, .075, .13), .006); m.rbox('paint', (s * .105, .60, .20), (.022, .15, .17), .010, rx(.15), 4)
        loft(S, 'seat', [(.02, .775, .095, .030, .025, 2.8), (.16, .785, .125, .038, .030, 2.8), (.38, .795, .125, .040, .030, 2.8), (.52, .80, .105, .034, .028, 2.7)], 7)
        X.tube('steel', [(-.11, .745, .48), (-.11, .82, .56), (-.11, .82, .98), (.11, .82, .98), (.11, .82, .56), (.11, .745, .48)], .009, 8)
        X.rbox('cargo', (0, 1.045, .775), (.46, .42, .44), .022, None, 4); X.rbox('stripe', (0, .93, .775), (.466, .05, .446), .010); X.rbox('steel', (0, 1.245, .775), (.474, .030, .452), .010); X.rbox('chrome', (0, 1.225, 1.004), (.06, .05, .014), .004)
        for x in (-.16, .16): X.rbox('chrome', (x, 1.235, .548), (.05, .03, .012), .004)
        fender(FB, 'chrome', zr, R, R + .040, .058, -62, 72, .035)
        G.rbox('rim', (0, .335, .02), (.19, .17, .30), .05, None, 4); turned(G, 'rim', [(-.115, .001), (-.112, .060), (-.095, .074), (.095, .074), (.112, .060), (.115, .001)], 26, np.eye(3), (0, .335, -.03)); cylinder(G, (0, .40, -.07), -.24, .062, .17, 8); G.tube('steel', [(0, .56, .00), (0, .60, .10), (0, .60, .20)], .024, 10)
        E.tube('chrome', [(.03, .55, -.15), (.07, .47, -.22), (.105, .30, -.18), (.115, .25, .0), (.12, .27, .25)], .015, 10); E.tube('chrome', [(.12, .27, .24), (.125, .34, .82)], .034, 14, mouth=True); E.rbox('rig_edge', (.158, .31, .52), (.004, .035, .26), .002, rx(-.12), 2)
        for y in (0, 1): m.tube('steel', [(-.075, .345 + .035 * y, .10), (-.075, R - .045 + .09 * y, zr)], .007, 6)
        FB.rbox('steel', (0, .715, .80), (.13, .020, .28), .008); tail((0, .70, .93), .08, .05); plate(LB, (0, .585, .945), -.15); LB.rbox('steel', (0, .655, .90), (.05, .10, .03), .006)
        for s in (1, -1): blinker(LB, (s * .14, .70, .86), s, True)
    elif k in ('cruiser', 'policebike'):
        pol = k == 'policebike'; fork(H + .13, 'chrome' if not pol else 'rim'); fender(f, 'paint', zf, R, R + .040, .084, -66, 112, .115 if not pol else .07, flat=3.2)
        for s in (1, -1): f.tube('chrome', [(s * .090, R + .20, zf + .16), (s * .11, R, zf)], .007, 8)
        lz = line(.90)[2] - .175; lamp(f, (0, .895, lz), .098, .13); lamps['head'].append([0, .895, lz - .02]); f.tube('chrome', [(0, .82, lz + .06), line(.84)], .016, 8)
        if not pol:
            for s in (1, -1): lamp(f, (s * .165, .835, lz + .055), .052, .06); f.tube('chrome', [(s * .165, .80, lz + .09), (s * .06, .82, lz + .13)], .008, 8)
        for s in (1, -1): blinker(f, (s * (.235 if not pol else .20), .80, lz + .085), s)
        f.tube('chrome', [(-bx, by, bz), (-.33, by + .03, hz + .16), (-.22, by + .07, hz + .06), (-.09, .985, hz + .06), (.09, .985, hz + .06), (.22, by + .07, hz + .06), (.33, by + .03, hz + .16), (bx, by, bz)], .0135, 10); grips(f, ((bx - .02, by + .012, bz - .125), (bx + .012, by, bz)), .0185)
        for s in (1, -1): mirror(f, (s * .30, by + .04, hz + .14), (s * .40, 1.27, hz + .13), .125, .085)
        st = lambda *q: m.tube('steel', q, .0195, 10); st(line(H - .05), (0, .52, zf + .40), (0, .22, zf + .55), (0, .20, .10)); st(line(H + .05), (0, .80, -.05), (0, .62, .22), (0, .52, .40))
        for s in (1, -1): st((s * .09, .24, .10), (s * .10, .42, .42), (s * .10, .52, .40)); m.tube('steel', [(s * .11, .30, .30), (s * .12, R, zr)], .019, 10); m.tube('chrome', [(s * .135, R + .05, zr - .04), (s * .125, .60, .46)], .017, 10); [m.tube('chrome', [(s * (.135 - .008 * q), R + .09 + .19 * q, zr - .075 - .22 * q), (s * (.135 - .008 * q), R + .100 + .19 * q, zr - .085 - .22 * q)], .030, 12) for q in np.linspace(.05, .95, 9)]
        loft(T, 'paint', [(-.40, .845, .070, .060, .055, 2.3), (-.30, .855, .130, .085, .090, 2.2), (-.14, .845, .155, .095, .105, 2.2), (.02, .815, .125, .080, .080, 2.2), (.15, .765, .055, .050, .045, 2.2)], 8)
        T.rbox('chrome', (0, .925, -.17), (.075, .018, .26), .008, rx(.12), 3); clocks(T, (0, .948, -.20), .14, 1, .050)
        for s in (1, -1): turned(T, 'chrome', [(-.004, .022), (.006, .022), (.012, .014), (.013, .001)], 16, rx(.1) @ rz(-s * .5) @ AXY, (s * .085, .918, -.10)); T.rbox('chrome', (s * .152, .86, -.16), (.006, .026, .12), .003)
        if not pol: loft(S, 'seat', [(.12, .700, .080, .030, .030, 2.6), (.26, .655, .165, .040, .035, 2.6), (.40, .660, .185, .050, .040, 2.6), (.50, .715, .150, .055, .050, 2.6), (.62, .755, .120, .040, .035, 2.6), (.80, .765, .105, .035, .030, 2.6)], 8); S.tube('chrome', [(-.12, .52, .72), (-.125, .80, .84), (-.09, 1.08, .92), (.09, 1.08, .92), (.125, .80, .84), (.12, .52, .72)], .0105, 8); S.rbox('seat', (0, 1.00, .895), (.20, .16, .045), .02, rx(.28), 4)
        else: loft(S, 'seat', [(.10, .730, .080, .030, .030, 2.6), (.24, .715, .165, .045, .040, 2.6), (.38, .730, .180, .055, .045, 2.6), (.52, .765, .150, .045, .045, 2.6), (.70, .775, .130, .040, .035, 2.6)], 8)
        fender(FB, 'paint', zr, R, R + .045, .090, -52, 88, .10, flat=3.2)
        for s in (1, -1): FB.tube('chrome', [(s * .098, .60, .50), (s * .105, .56, .86), (s * .07, .42, 1.07)], .0095, 8)
        # the V-twin
        turned(G, 'rim', [(-.13, .001), (-.128, .10), (-.10, .125), (.10, .125), (.128, .10), (.13, .001)], 30, np.eye(3), (0, .33, -.10)); G.rbox('rim', (0, .29, -.07), (.20, .18, .40), .05, None, 4); G.rbox('rim', (0, .31, .20), (.20, .20, .22), .05, None, 4); turned(G, 'chrome', [(0, .115), (.018, .110), (.030, .080), (.034, .001)], 30, np.eye(3), (.125, .33, -.10)); G.rbox('chrome', (-.125, .315, .06), (.035, .19, .44), .02, rx(0), 4)
        for t_ in (-.40, .40):
            top, up, R_ = cylinder(G, (0, .43, -.10 + t_ * .17), t_, .083, .20, 9, 'rim', 'chrome'); 
        turned(G, 'chrome', [(0, .078), (.025, .080), (.045, .066), (.050, .001)], 28, np.eye(3), (.115, .575, -.10)); G.rbox('steel', (.075, .575, -.10), (.09, .07, .08), .02)
        for q, y in ((-.24, 0), (.03, .02)): E.tube('chrome', [(.05, .58, -.10 + q), (.125, .52, -.13 + q), (.150, .32, -.10 + q), (.165, .235 + y * 3.2, .10 + q), (.17, .235 + y * 3.2, .30)], .0215, 12)
        for y in (0, .075 if not pol else 0): E.tube('chrome', [(.17, .235 + y, .28), (.175, .245 + y, 1.02)], .040, 16, mouth=True)
        if pol: E.tube('chrome', [(-.17, .235, .10), (-.175, .245, 1.02)], .040, 16, mouth=True)
        for s in (1, -1): m.rbox('rubber', (s * .30, .335 if not pol else .31, -.32 if not pol else -.17), (.10, .022, .30 if pol else .24), .008, rx(-.18 if not pol else 0), 3); m.tube('steel', [(0, .25, -.28 if not pol else -.14), (s * .28, .32 if not pol else .295, -.30 if not pol else -.16)], .012, 8); m.tube('chrome', [(s * .10, .24, zf + .56), (s * .30, .26, zf + .50), (s * .315, .50, zf + .50), (s * .06, .56, zf + .42)], .014, 10)
        m.rbox('steel', (-.135, .31, .52), (.030, .045, .62), .012, rx(-.02), 3)  # belt guard
        if not pol:
            for s in (1, -1): loft(X, 'seat', [(.52, .45, .045, .12, .13, 4.), (.70, .45, .052, .13, .14, 4.5), (.92, .45, .045, .12, .12, 4.)], 5, 26, t=(s * .185, 0, 0)); X.rbox('seat', (s * .195, .545, .72), (.125, .09, .40), .03, None, 4); [X.rbox('chrome', (s * .262, .47, z_), (.006, .05, .022), .003, None, 2) for z_ in (.64, .82)]
        else:
            for s in (1, -1): loft(X, 'paint', [(.44, .50, .060, .13, .14, 4.), (.62, .50, .085, .15, .16, 4.5), (.92, .51, .085, .15, .15, 4.5), (1.06, .52, .055, .12, .11, 4.)], 6, 30, t=(s * .215, 0, 0)); X.rbox('chrome', (s * .302, .56, .75), (.006, .012, .46), .003, None, 2); X.rbox('steel', (s * .300, .60, .75), (.010, .030, .07), .004)
            X.rbox('steel', (0, .81, .93), (.30, .030, .26), .010); X.rbox('steel', (0, .905, .95), (.23, .16, .20), .02); X.rbox('trim', (0, .905, .845), (.18, .10, .010), .004); X.tube('trim', [(.10, .98, 1.02), (.105, 1.72, 1.10)], .0035, 5)
            # the wind screen on the bars
            for inner in (0, 1):
                V = np.linspace(-1, 1, 21); Y = np.linspace(.86, 1.44, 14); GG = np.zeros((14, 21, 3))
                for i, y in enumerate(Y): t = (y - .86) / .58; w_ = .245 * (1 - .10 * t - .45 * t**7) * (1. if t > .12 else .75 + 2.1 * t); GG[i, :, 0] = V * w_; GG[i, :, 1] = y - .02 * t * V**2; GG[i, :, 2] = lz - .02 + .22 * t + .10 * np.abs(V)**2.2 + .005 * inner
                N_ = outward(GG, np.array([0, 1.1, 5. if not inner else -5.]) * np.ones_like(GG)); f.grid('paint', GG[:5], None, None, False, N_[:5]); f.grid('glass_f', GG[4:], None, None, False, N_[4:])
            f.tube('chrome', [(-.10, .96, lz + .06), (-.10, 1.08, hz + .02)], .006, 6); f.tube('chrome', [(.10, .96, lz + .06), (.10, 1.08, hz + .02)], .006, 6)
        tail((0, .60, 1.075) if not pol else (0, .60, 1.075), .10, .06); LB.rbox('paint', (0, .60, 1.045), (.07, .07, .06), .02); plate(LB, (0, .475, 1.115), -.22); LB.rbox('steel', (0, .53, 1.085), (.05, .09, .02), .006)
        for s in (1, -1): blinker(LB, (s * .15, .60, 1.04), s, True)
    else:  # sport
        fork(H + .06, 'rig_edge'); fender(f, 'paint', zf, R, R + .028, .078, -48, 74, .055)
        for s in (1, -1): f.rbox('rim', (s * .098, R + .10, zf + .085), (.040, .085, .055), .012, rx(rake)); f.tube('chrome', [(s * legs, H + .02, line(H + .02)[2]), (s * .17, by + .012, bz - .06), (s * bx, by, bz)], .0125, 10)
        grips(f, ((bx - .125, by + .006, bz - .025), (bx, by, bz)), .0165); clocks(F, (0, .985, hz - .07), 1.05, 2, .042)
        # the nose and the flanks
        nz = zf + .03; loft(F, 'paint', [(nz - .06, .825, .070, .035, .045, 2.6), (nz + .01, .84, .155, .065, .085, 2.5), (nz + .10, .845, .205, .085, .130, 2.5), (nz + .20, .845, .225, .090, .175, 2.6)], 7, 34, (True, False)); 
        for s in (1, -1): F.rbox('trim', (s * .083, .842, nz - .030), (.125, .062, .06), .022, ry(-s * .42) , 4); F.rbox('lamp_head', (s * .083, .842, nz - .040), (.105, .046, .055), .018, ry(-s * .42), 4); lamps['head'].append([s * .083, .842, nz - .08])
        for inner in (0, 1):
            V = np.linspace(-1, 1, 19); Y = np.linspace(0, 1, 11); GG = np.zeros((11, 19, 3))
            for i, t in enumerate(Y): GG[i, :, 0] = V * .165 * (1 - .28 * t**2.2) * (1 - .0 * t); GG[i, :, 1] = .895 + .185 * t - .06 * V**2 * (1 - .3 * t); GG[i, :, 2] = nz + .055 + .225 * t + .10 * V**2 + .004 * inner
            F.grid('glass_f', GG, None, None, False, outward(GG, np.array([0, .8, 4. if not inner else -4.]) * np.ones_like(GG)))
        for s in (1, -1):
            for inner in (0, 1):  # flank: from behind the front wheel back to the engine, open below the tank
                n_, k_ = 22, 14; GG = np.zeros((n_, k_, 3))
                for i, u in enumerate(np.linspace(0, 1, n_)):
                    z = nz + .13 + .72 * u; hi = .90 - .10 * u - .16 * u**3; lo = .62 - .42 * np.sin(min(u * 1.55, 1.) * np.pi / 2) + .10 * u**6
                    for j, v in enumerate(np.linspace(0, 1, k_)): y = hi + (lo - hi) * v; GG[i, j] = (s * (.222 - .050 * v**1.6 - .10 * v**7 - .035 * u**3 + .012 * np.sin(v * np.pi) - .004 * inner), y, z - .10 * (1 - v) * u * .6)
                F.grid('paint' if not inner else 'under', GG, None, None, False, outward(GG, np.array([0, .55, 0.]) * np.ones_like(GG)) * (1 if not inner else -1))
            for i in range(4): F.rbox('under', (s * .204, .60 - .035 * i, -.10 + .02 * i), (.012, .014, .15), .005, rx(.35), 2)
            F.tube('steel', [(s * .20, .90, nz + .20), (s * .30, 1.00, nz + .24)], .008, 8); F.rbox('paint', (s * .315, 1.01, nz + .245), (.12, .065, .06), .022, None, 4); F.rbox('mirror', (s * .315, 1.01, nz + .2765), (.10, .048, .003), .0012, None, 2); blinker(F, (s * .245, .80, nz + .16), s)
        for s in (1, -1): m.tube('rig_edge', [line(H) + [s * .03, 0, 0], (s * .15, .74, -.12), (s * .135, .52, .20), (s * .10, .40, .24)], .024, 8); m.tube('rig_edge', [(s * .105, .40, .22), (s * .125, .36, .45), (s * .105, R, zr)], .023, 8); m.tube('steel', [(s * .10, .62, .20), (s * .09, .78, .62)], .014, 8)
        loft(T, 'paint', [(-.32, .82, .100, .070, .060, 2.6), (-.22, .845, .150, .085, .090, 2.5), (-.06, .85, .160, .080, .100, 2.5), (.08, .81, .110, .055, .070, 2.5), (.14, .785, .080, .035, .040, 2.5)], 8); turned(T, 'rim', [(-.004, .032), (.005, .032), (.009, .024), (.010, .001)], 20, rx(.08) @ AXY, (0, .932, -.15))
        loft(S, 'seat', [(.08, .775, .080, .025, .020, 2.8), (.20, .775, .130, .030, .025, 2.8), (.32, .785, .130, .030, .025, 2.8)], 6); loft(S, 'seat', [(.40, .865, .090, .026, .02, 2.8), (.52, .885, .095, .028, .02, 2.8), (.62, .90, .075, .024, .02, 2.8)], 6)
        loft(FB, 'paint', [(.10, .72, .110, .035, .06, 2.5), (.28, .745, .135, .045, .085, 2.5), (.44, .785, .125, .070, .090, 2.5), (.62, .84, .100, .055, .060, 2.4), (.78, .875, .065, .032, .030, 2.3)], 7); FB.rbox('steel', (0, .70, .74), (.11, .014, .30), .006, rx(-.45), 3)
        G.rbox('rim', (0, .36, -.03), (.34, .24, .34), .05, None, 4); G.rbox('steel', (0, .54, -.12), (.33, .20, .17), .02, rx(-.35)); [G.rbox('rim', (0, .47 + .024 * i, -.10 - .009 * i), (.36, .007, .20), .003, rx(-.35), 2) for i in range(8)]; [turned(G, 'chrome', [(0, .085), (.014, .080), (.020, .001)], 24, np.eye(3) if s > 0 else ry(np.pi), (s * .165, .36, .04)) for s in (1, -1)]
        for x in (-.09, -.03, .03, .09): E.tube('rig_edge', [(x, .56, -.23), (x, .42, -.30), (x * .8, .24, -.18), (x * .4 + .02, .20, .02)], .017, 8)
        E.tube('rig_edge', [(.03, .20, 0.), (.09, .22, .20), (.135, .30, .34)], .026, 10); turned(E, 'rig_edge', [(-.23, .001), (-.23, .040), (-.20, .056), (.18, .056), (.23, .042), (.232, .030), (.20, .028)], 24, rx(.26) @ ry(np.pi / 2) @ np.eye(3), (.155, .37, .60)); 
        for y in (0, 1): m.tube('steel', [(-.09, .36 + .04 * y, .16), (-.09, R - .05 + .10 * y, zr)], .007, 6)
        tail((0, .872, .812), .12, .038); plate(LB, (0, .60, .875), -.42); LB.rbox('steel', (0, .715, .80), (.06, .30, .015), .005, rx(-.42)); LB.tube('steel', [(-.15, .74, .795), (.15, .74, .795)], .006, 6)
        for s in (1, -1): blinker(LB, (s * .15, .74, .80), s, True)
        for s in (1, -1): m.rbox('rubber', (s * .235, .415, .265), (.085, .020, .026), .007); m.tube('rig_edge', [(s * .12, .42, .25), (s * .20, .415, .265)], .012, 8)
    if k in ('courier',):
        for s in (1, -1): m.rbox('rubber', (s * .245, .375, .055), (.095, .024, .030), .008); m.tube('steel', [(0, .28, .05), (s * .20, .37, .055)], .011, 8)
    if k != 'scooter':  # side stand, the second pair of pegs, cables
        m.tube('steel', [(-.08, .27, .02), (-.205, .015, .09)], .011, 8); m.rbox('steel', (-.215, .010, .095), (.05, .012, .04), .004); px, py, pz = c['peg2']
        for s in (1, -1): m.rbox('rubber', (s * (px + .01), py, pz), (.085, .020, .026), .007); m.tube('steel', [(s * .09, py + .03, pz - .06), (s * px * .9, py, pz)], .010, 8)
    # what hangs on the steering is stored in its own space, so it turns round the steering head
    st = Mesh(); merge(st, f, rx(rake).T, -(rx(rake).T @ head)); wf = wheel(R, W * .86, c['rr'], c['hub'], c.get('disc', 0), c.get('white', False)); wr = wheel(R, W, c['rr'], c['hub'], c.get('disc', 0) * .8, c.get('white', False))
    nodes = [('body', m, (0, 0, 0)), ('steering', st, tuple(head)), ('wheel', wf, (0, 0, 0)), ('wheel2', wr, (0, 0, 0))]; own = []
    boxes = {}
    for q, me in parts.items():
        if me.p: nodes.append((q, me, (0, 0, 0))); own.append(q); A = np.vstack([np.concatenate(v[0]) for v in me.p.values()]); boxes[q] = [[round(float(x), 3) for x in A.min(0)], [round(float(x), 3) for x in A.max(0)]]
    tris = write_glb(f'{OUT}/{k}.glb', nodes); print(k, tris, 'tris')
    sy, sz = c['seat']; s2y, s2z = c['seat2']; L = c['L']; hw = .36 if k != 'cruiser' else .40; top = 1.05
    ax_l = rx(rake).T @ (np.array([0, R, zf]) - head)
    d = dict(bike=True, length=L, half_width=hw, height=1.20, belt=.80, rock=.24, wheel_radius=R, axles=[zf, zr], track=0., track2=0., dual=0., doors=[90., 90., 90., 90.], hood=[-90.], deck=[90.], roof=[0., .1], steering=[float(q) for q in head], rake=rake, front=[float(q) for q in ax_l],
        driver=[0., sy, sz], pillion=[0., s2y, s2z], grips=[bx - .05, by, bz - .008], pegs=list(c['peg']), pegs2=list(c['peg2']), lamps=lamps, windshield=[zf, .85, zf + .1, 1.2], glass_v=.4, glass_half=[.2, .2], wheel_half_width=W, parts=[], handles=[], mirrors=[[.32, 1.2, hz], [-.32, 1.2, hz], [0, 1.2, hz]], lid=False, bits=boxes)
    return d
if __name__ == '__main__':
    pick = sys.argv[1:] or list(KINDS); p = f'{OUT}/bikes.json'; old = json.load(open(p)) if os.path.exists(p) else {}
    for k in pick: old[k] = build(k)
    json.dump({k: old[k] for k in KINDS if k in old}, open(p, 'w'), indent=1)

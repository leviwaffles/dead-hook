"""Converts the CC0 recordings in .cache and synthesises the sounds that have no CC0 source. Run from the project root."""
import numpy as np, soundfile as sf, os, glob, sys
from scipy.signal import butter, sosfilt, fftconvolve, resample_poly
SR = 44100; OUT = 'assets/audio'; C = '.cache'; os.makedirs(OUT, exist_ok=True); rng = np.random.default_rng(7)
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo, hi], 'band', fs=SR, output='sos'), x, axis=0)
def lp(x, f, o=2): return sosfilt(butter(o, f, 'low', fs=SR, output='sos'), x, axis=0)
def hp(x, f, o=2): return sosfilt(butter(o, f, 'high', fs=SR, output='sos'), x, axis=0)
def norm(x, p=0.9): return x / (np.abs(x).max() + 1e-9) * p
def noise(n): return rng.standard_normal(n)
def T(s): return np.arange(int(s * SR)) / SR
def loop(x, f=0.5):  # crossfade the tail into the head
    n = int(f * SR); w = np.linspace(0, 1, n); w = w[:, None] if x.ndim > 1 else w; y = x[:-n].copy(); y[:n] = x[:n] * np.sqrt(w) + x[-n:] * np.sqrt(1 - w); return y
def save(name, x, ogg=False, p=0.9):
    y = norm(x, p).astype(np.float32)
    if not ogg: return sf.write(f'{OUT}/{name}.wav', y, SR, subtype='PCM_16')
    with sf.SoundFile(f'{OUT}/{name}.ogg', 'w', SR, 1 if y.ndim == 1 else y.shape[1], format='OGG', subtype='VORBIS') as f:
        for i in range(0, len(y), 4096): f.write(y[i:i + 4096])
def load(p, mono=True):
    x, r = sf.read(p); x = x.mean(1) if mono and x.ndim > 1 else x
    if r != SR: x = resample_poly(x, SR, r, axis=0)
    return x
def trim(x, th=0.02):
    i = np.where(np.abs(x) > th * np.abs(x).max())[0]; return x[max(0, i[0] - 200):i[-1] + 2000]
def fade(x, n=600): x = x.copy(); x[-n:] *= np.linspace(1, 0, n); return x
def rev(x, s=2.2, wet=0.35, bright=3500):
    t = T(s); ir = lp(noise(len(t)), bright) * np.exp(-t * 5 / s); y = fftconvolve(x, ir / np.sqrt((ir**2).sum())); y[:len(x)] = y[:len(x)] * wet + x; return y
# --- recordings
save('rain', load(f'{C}/rain1.ogg', False), True); save('rain_window', loop(load(f'{C}/window.wav')), True); save('gutter', loop(load(f'{C}/gutter.mp3')), True)
save('traffic', loop(load(f'{C}/traffic.ogg')), True); save('thunder_a', load(f'{C}/x_sfx2/sfx100v2_thunder_01.ogg'), True); save('thunder_b', load(f'{C}/thunder.ogg'), True)
hits = sorted(glob.glob(f'{C}/x_punches/hits/*.flac'))
for i, k in enumerate([0, 3, 6, 9, 13, 17]):
    x = fade(trim(load(hits[k]))); t = np.arange(len(x)) / SR; save(f'punch_{i}', norm(x) + 0.8 * np.sin(2 * np.pi * (48 * t + 60 * (1 - np.exp(-t * 30)) / 30)) * np.exp(-t * 16))
for i, k in enumerate([21, 24, 27]): save(f'block_{i}', lp(fade(trim(load(hits[k]))), 1800))
for i, s in enumerate(['L1', 'R1', 'L2', 'R2', 'L3', 'R3']):
    x = trim(load(f'{C}/x_steps/Fantozzi-footsteps/ogg/Fantozzi-Stone{s}.ogg')); w = trim(load(f'{C}/x_sfx2/sfx100v2_footstep_wet_0{i % 3 + 1}.ogg')); n = max(len(x), len(w)); y = np.zeros(n); y[:len(x)] += norm(x); y[:len(w)] += 0.45 * norm(w); save(f'step_{i}', fade(y))
for n, f in dict(door_open='Car_Door_Open', door_close='Car_Door_Close', horn='Car_Horn', starter='Car_Engine_Start_Up').items(): save(n, load(f'{C}/x_cars/{f}.ogg'))
cl = sorted(glob.glob(f'{C}/x_clang/*.wav'))
for i in range(4):
    g = load(f'{C}/x_breaks/bfh1_metal_hit_0{i + 1}.ogg'); b = load(f'{C}/x_breaks/bfh1_metal_falling_0{i + 1}.ogg'); c = lp(load(cl[i * 5]), 2500); n = max(len(g), len(b), len(c)); y = np.zeros(n)
    y[:len(g)] += norm(g); y[:len(b)] += .5 * norm(b); y[:len(c)] += .35 * norm(c); t = np.arange(n) / SR; save(f'crash_{i}', y + 1.2 * np.exp(-t * 14) * lp(noise(n), 180) * 4)
save('glass_0', load(f'{C}/glass.wav')); save('glass_1', load(f'{C}/x_breaks/bfh1_glass_breaking_01.ogg')); save('ui', load(f'{C}/x_sfx2/sfx100v2_switch_01.ogg')); save('lock', load(f'{C}/x_sfx2/sfx100v2_lock_open_01.ogg')); save('whoosh', load(f'{C}/x_sfx2/sfx100v2_air_01.ogg'))
# --- synthesised
def tone(ph): return np.tanh(1.8 * sum(np.sin(k * ph) / k**1.1 for k in range(1, 9)))
t = T(4.6); f = 620 + 760 * np.where(t % 4.6 < 1.7, 1 - np.exp(-(t % 4.6) * 2.2), np.exp(-((t % 4.6) - 1.7) * .95)); s = bp(tone(2 * np.pi * np.cumsum(f) / SR), 500, 3800); save('siren_wail', loop(np.concatenate([s, s[:22050]]), .5), p=.8)
t = T(3.6); f = 650 + 800 * (0.5 - 0.5 * np.cos(2 * np.pi * t / .36))**.6; save('siren_yelp', bp(tone(2 * np.pi * np.cumsum(f) / SR), 500, 3800), p=.8)
seg = []
for fn in (lambda u: 900 + 900 * (u * 8 % 1), lambda u: np.where(u * 6 % 1 < .5, 1500, 1100), lambda u: 2000 - 1000 * (u * 3 % 1), lambda u: 1300 + 500 * np.sin(2 * np.pi * 12 * u)):
    u = T(1.6); seg.append(tone(2 * np.pi * np.cumsum(fn(u)) / SR))
save('car_alarm', bp(np.concatenate(seg), 700, 4500), p=.7)
def engine(rate, rough, n=2.0):  # cross-plane V8: uneven bank pulses through exhaust resonances. rate = crank rev/s, whole cycles so it loops
    cyc = max(1, round(n * rate / 2)); L = int(cyc * 2 / rate * SR); y = np.zeros(L); order = [0, .125, .25, .375, .5, .625, .75, .875]; amp = [1, .62, .9, .7, 1.05, .58, .82, .74]
    for c in range(cyc):
        for o, a in zip(order, amp): y[int((c + o + rng.normal(0, .0025 * rough)) / cyc * L) % L] += a * (1 + rng.normal(0, .08 * rough))
    k = T(.09); ir = np.exp(-k * 55) * (np.sin(2 * np.pi * 74 * k) + .7 * np.sin(2 * np.pi * 131 * k) + .35 * np.sin(2 * np.pi * 262 * k + 1) + .16 * np.sin(2 * np.pi * 610 * k)) + .12 * noise(len(k)) * np.exp(-k * 90)
    z = np.real(np.fft.ifft(np.fft.fft(y) * np.fft.fft(ir, L))); nz = np.real(np.fft.ifft(np.fft.fft(noise(L)) * np.fft.fft(np.exp(-T(.02) * 300) * np.sin(2 * np.pi * 420 * T(.02)), L))); return np.tanh(1.6 * norm(z) + .05 * norm(nz))
save('engine_idle', engine(12, 1.6)); save('engine_low', engine(26, .8)); save('engine_high', engine(58, .4))
n = int(3.5 * SR); w = noise(n); tt = np.arange(n) / SR
save('skid', loop(bp(w, 700, 1500, 3) + .5 * bp(w, 2000, 5000) + .3 * norm(bp(w, 880, 960, 2)), .5)); save('wet_road', loop(bp(w, 900, 7000) * (1 + .15 * np.sin(2 * np.pi * 3 * tt)), .5)); save('steam', loop(hp(noise(n), 2500), .5), p=.6)
t = T(2); save('neon', sum(np.sin(2 * np.pi * 120 * k * t) / k for k in range(1, 14)) * .4 + .06 * hp(noise(len(t)), 5000), p=.5)
n = int(16 * SR); tt = np.arange(n) / SR; env = np.sin(np.pi * tt / 16)**1.4; r = lp(noise(n), 95, 3) * 6 + bp(noise(n), 90, 260) * .7
for b in np.arange(1, 15, .82):
    for d in (0, .16):
        i = int((b + d) * SR); k = T(.14); r[i:i + len(k)] += 3 * np.exp(-k * 40) * lp(noise(len(k)), 420) * 3
r += .25 * bp(noise(n), 2700, 3100, 3) * np.clip(np.sin(2 * np.pi * tt / 9 - 1), 0, 1); save('subway', r * env, True)
t = T(1.1); hb = np.zeros(len(t))
for d, a in ((0, 1), (.27, .7)): u = np.clip(t - d, 0, None); hb += a * (t >= d) * np.sin(2 * np.pi * 52 * u) * np.exp(-u * 17)
save('heartbeat', hb); t = T(.5); save('wiper', bp(noise(len(t)), 300, 1400) * np.sin(np.pi * t / .5)**2 + .1 * np.sin(2 * np.pi * (380 + 90 * t) * t) * np.sin(np.pi * t / .5)**6, p=.5)
t = T(.9); save('splash', bp(noise(len(t)), 500, 6000) * np.minimum(t * 25, 1) * np.exp(-t * 5.5))
for i in range(3):  # radio chatter: unintelligible speech-like formant bursts between squelches
    n = int((1.6 + i * .5) * SR); tt = np.arange(n) / SR; sy = np.clip(np.sin(2 * np.pi * (3.4 + .5 * i) * tt + np.sin(5 * tt)), 0, 1)**.5; ph = 2 * np.pi * np.cumsum(115 + 22 * np.sin(2.3 * tt + i) + 9 * np.sin(11 * tt)) / SR; src = sum(np.sin(k * ph) for k in range(1, 26)); a = .5 + .5 * np.sin(7.3 * tt + i * 2)
    v = (bp(src, 450, 800) * a + bp(src, 1100, 1900) * (1 - a)) * sy + bp(noise(n), 1500, 3000) * .5 * (sy < .2); y = np.tanh(3 * norm(bp(v, 450, 2900))) + .12 * noise(n); q = int(.09 * SR); y[:q] = noise(q) * .8; y[-q:] = noise(q) * .8; save(f'radio_{i}', bp(y, 400, 3200), p=.6)
# --- music
def mix(L, ev):
    x = np.zeros(int(L * SR) + SR * 8)
    for at, s in ev: i = int(at * SR); x[i:i + len(s)] += s[:len(x) - i]
    k = int(L * SR); y = x[:k].copy(); m = len(x) - k; y[:m] += x[k:]; return y
def pad(f, d, a=.3): t = T(d); e = np.sin(np.pi * np.clip(t / d, 0, 1))**1.2; s = sum(np.sin(2 * np.pi * f * k * (1 + dt) * t + p) / k**1.6 for k in range(1, 7) for dt, p in ((-.0022, 0), (.0017, 1.3), (.0004, 2.2))); return a * e * lp(s, 900) * (1 + .15 * np.sin(2 * np.pi * .23 * t))
def piano(f, a=.5): t = T(5); return a * rev(sum(np.sin(2 * np.pi * f * k * np.sqrt(1 + .0004 * k * k) * t) * np.exp(-t * (1 + .7 * k)) / k**1.5 for k in range(1, 8)) * np.minimum(t * 200, 1), 4, .5, 2200)
D, Eb, F, G, A, Bb, C5 = 73.42, 77.78, 87.31, 98., 110., 116.54, 130.81; ev = []
for i, (r, th, fi) in enumerate([(D, F, A), (D, F, Bb), (G / 2, Bb, D * 2), (A / 2, C5, Eb * 2)] * 2): ev += [(i * 12, pad(r / 2, 15, .5)), (i * 12, pad(r, 15, .3)), (i * 12 + 2, pad(th * 2, 12, .1)), (i * 12 + 4, pad(fi * 2, 11, .08))]
for at, f in ((3, 4 * D), (9.5, 4 * F), (14, 4 * D), (22, 4 * Bb / 2), (31, 4 * G / 2), (38, 4 * Eb), (45, 4 * D), (53, 4 * A), (60, 4 * F), (71, 4 * Eb), (79, 4 * D), (88, 4 * A / 2)): ev.append((at, piano(f, .16)))
save('music_ambient', np.stack([mix(96, ev), np.roll(mix(96, ev), 500)], 1), True, .7)
bpm = 104; b = 60 / bpm; ev = []; k1 = T(.4); kick = np.sin(2 * np.pi * (45 * k1 + 5 * (1 - np.exp(-k1 * 28)))) * np.exp(-k1 * 8); sn = T(.35); snare = (bp(noise(len(sn)), 900, 5000) + .6 * np.sin(2 * np.pi * 180 * sn)) * np.exp(-sn * 14); h = T(.06); hat = hp(noise(len(h)), 7000) * np.exp(-h * 70)
def bass(f): t = T(b * .48); return lp(np.sign(np.sin(2 * np.pi * f * t)) + np.sin(np.pi * f * t), 420) * np.exp(-t * 7)
for bar in range(16):
    root = [D, D, Eb, D, D, F, Eb, A / 2][bar % 8] / 2 * 2
    for e in range(8): ev.append(((bar * 4 + e / 2) * b, .34 * bass(root * (2 if e in (3, 7) else 1) / 1)))
    for q in (0, 1.5, 2.5): ev.append(((bar * 4 + q) * b, .95 * kick))
    for q in (1, 3): ev.append(((bar * 4 + q) * b, .22 * rev(snare, 1.2, .3)))
    for q in range(16): ev.append(((bar * 4 + q / 4) * b, (.07 if q % 4 == 2 else .035) * hat))
    if bar % 2 == 0: ev += [(bar * 4 * b, pad(root * 4, 8 * b, .1)), (bar * 4 * b, pad(root * 4 * 1.0595, 8 * b, .05))]
save('music_chase', mix(64 * b, ev), True, .8); print(len(os.listdir(OUT)), 'files')
# --- fights: four voices (CC0 recordings), pitched down, with short efforts, pain, going down, and lying there groaning
Y = f'{C}/x_grunts/y/yelling sounds'
def slow(x, k): return resample_poly(x, 100, int(round(100 * k)))
def voice(f, k, cut=5200, most=9.): x = hp(lp(fade(trim(load(f), .04), 1200), cut), 90); x = slow(x, k)[:int(most * SR)]; return fade(np.tanh(norm(x) * 1.6), 2500)
def exists(p): return os.path.exists(p)
if exists(Y):
    HURT = [['1yell1', '1yell16', '1yell9', '1yell7'], ['2yell1', '2yell7', '2yell9', '2yell2'], ['3grunt3', '3yell3', '3yell4', '3yell5'], ['yell12', 'yell13', 'yell6', 'yell7']]
    FALL = [['1yell3', '1yell11'], ['2yell11', '2yell10'], ['3grunt6', '3yell11'], ['yell8', 'yell3']]; K = [.70, .72, .76, .82]
    for v in range(4):
        for i, n in enumerate(HURT[v]): save(f'hurt_{v}_{i}', voice(f'{Y}/{n}.wav', K[v]), p=.8)
        for i, n in enumerate(FALL[v]): save(f'fall_{v}_{i}', voice(f'{Y}/{n}.wav', K[v] * .95), p=.8)
        for i, n in enumerate(HURT[v][:2] if v != 2 else ['3grunt4', '3grunt5']):  # a breath pushed out behind the swing
            x = voice(f'{Y}/{n}.wav', K[v] * .9, 2400, .26); t = np.arange(len(x)) / SR; save(f'effort_{v}_{i}', x * np.exp(-t * 7) + .22 * bp(noise(len(x)), 500, 2600) * np.exp(-t * 11), p=.6)
    d = load(f'{C}/x_grunts/death.wav')
    for i, (a, b) in enumerate([(14.40, 16.0), (35.9, 37.25), (27.5, 28.5)]): save(f'moan_{i}', lp(slow(fade(d[int(a * SR):int(b * SR)], 6000), .85), 3200), p=.6)
    for i, k in enumerate([0, 3, 6, 9, 13, 17, 19, 23, 26, 30]):  # blows with weight behind them: knuckle, flesh, chest
        x = lp(fade(trim(load(hits[k]))), 5200); n = max(len(x), int(.42 * SR)); t = np.arange(n) / SR; y = np.zeros(n); y[:len(x)] += norm(x) * .8
        y += 1.15 * np.sin(2 * np.pi * (52 * t + (85 + 9 * i) * (1 - np.exp(-t * 34)) / 34)) * np.exp(-t * 15) + .55 * norm(bp(noise(n), 160, 620)) * np.exp(-t * 26) + .30 * norm(bp(noise(n), 1500, 3800)) * np.exp(-t * 85)
        save(f'punch_{i}', np.tanh(y * 1.3))
    for i in range(3):  # a body hitting wet pavement: hip, shoulder, cloth
        n = int(.75 * SR); t = np.arange(n) / SR; y = np.zeros(n)
        for at, g in ((0., 1.), (.11 + .03 * i, .7), (.24 + .04 * i, .35)):
            u = np.clip(t - at, 0, None); y += (t >= at) * g * (np.sin(2 * np.pi * (46 + 6 * i) * u) * np.exp(-u * 17) + .5 * norm(bp(noise(n), 120, 700)) * np.exp(-u * 24) + .12 * norm(bp(noise(n), 1800, 6000)) * np.exp(-u * 13))
        save(f'bodyfall_{i}', fade(y))
# --- tow gear: an electric winch, a chain running out, and steel dropping home
def ring(fs, ds, gs, n): t = np.arange(n) / SR; return sum(g * np.sin(2 * np.pi * f * t + i) * np.exp(-t * d) for i, (f, d, g) in enumerate(zip(fs, ds, gs)))
def tow():
    t = T(3.); w = 2 * np.pi * np.cumsum(118 + 2.5 * np.sin(2 * np.pi * 1.7 * t) + 1.2 * np.sin(2 * np.pi * 5.1 * t)) / SR; x = .5 * np.sin(w) + .32 * np.sin(2 * w + .4) + .2 * np.sin(5 * w) + .12 * np.sin(11 * w + 1) + .08 * np.sin(17 * w)
    x *= .82 + .18 * np.sin(w / 4); tick = np.zeros(len(t)); tick[::int(SR / 15)] = 1; tick = fftconvolve(tick, ring([1900, 3170, 4420], [90, 120, 160], [1, .6, .4], int(.05 * SR)))[:len(t)]
    save('winch', loop(lp(norm(x) + .30 * tick + .10 * bp(noise(len(t)), 300, 2400), 5200)), p=.7)
    n = int(1.1 * SR); y = np.zeros(n)
    for i in range(17): a = int((.03 + i * .052 + rng.uniform(-.012, .012)) * SR); k = rng.uniform(.85, 1.2); h = ring([2350 * k, 3890 * k, 5210 * k, 7100 * k], [55, 70, 95, 130], [1, .8, .5, .3], int(.12 * SR)) * rng.uniform(.35, 1.); y[a:a + len(h)] += h[:n - a]
    save('chain', fade(rev(y, .8, .2)), p=.6)
    n = int(.9 * SR); t = np.arange(n) / SR; y = ring([212, 347, 561, 893, 1480, 2210, 3350], [9, 11, 14, 18, 26, 34, 48], [.9, .8, .75, .55, .45, .3, .2], n) + 1.1 * np.sin(2 * np.pi * (58 * t + 1.6 * (1 - np.exp(-t * 40)))) * np.exp(-t * 20) + .8 * bp(noise(n), 700, 5200) * np.exp(-t * 120)
    save('clank', fade(np.tanh(rev(y, .7, .18)[:n] * 1.1)), p=.8)
tow()

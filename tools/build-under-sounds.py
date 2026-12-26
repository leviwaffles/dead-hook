"""What is heard under the street, made from nothing: wheels, brakes, horn, doors, wind, a man on two buckets and a rat. Writes assets/audio/under_*.wav."""
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, lfilter
R = 44100; rng = np.random.default_rng(31)
def band(x, a, b, o=2): return sosfilt(butter(o, [a, b], 'band', fs=R, output='sos'), x)
def low(x, a, o=2): return sosfilt(butter(o, a, 'low', fs=R, output='sos'), x)
def res(x, f, w): r = np.exp(-np.pi * w / R); return lfilter([1 - r], [1, -2 * r * np.cos(2 * np.pi * f / R), r * r], x)
def env(n, *p): t, v = zip(*p); return np.interp(np.linspace(0, 1, n), t, v)
def noise(n): return rng.normal(size=n)
def norm(x): return x / np.abs(x).max()
def save(n, x, peak=.8): sf.write(f'assets/audio/{n}.wav', (norm(x) * peak).astype('f4'), R, subtype='PCM_16')
def ring(make, L, over=.5):  # a loop: the end runs into the beginning
    n = int(L * R); m = int(over * R); x = make(n + m); w = np.linspace(0, 1, m); x[:m] = x[:m] * np.sqrt(w) + x[n:n + m] * np.sqrt(1 - w); return x[:n]
def hall(x, wet=.35, tail=1.2, lo=4200):  # tiles all round
    m = int(tail * R); ir = noise(m) * np.exp(-np.arange(m) / R * 6.9 / tail); ir = low(ir, lo); ir[0] = 0; n = len(x) + m; y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n); y = norm(y); z = np.zeros(n); z[:len(x)] = norm(x); return z * (1 - wet) + y * wet
def roll(n):
    t = np.arange(n) / R; x = norm(low(noise(n), 95)) * .8 + norm(band(noise(n), 110, 420)) * .42 + norm(band(noise(n), 700, 2400)) * .10 * (1 + .5 * np.sin(2 * np.pi * 1.5 * t))
    for i in range(int(n / R / .82) + 1):                                                                   # joints in the rail, two axles at a time
        for d in (0, .115): a = int((i * .82 + .1 + d) * R); m = int(.16 * R); k = norm(band(noise(m), 160, 1300)) * np.exp(-np.arange(m) / R * 38) * .75 + np.sin(2 * np.pi * 88 * np.arange(m) / R) * np.exp(-np.arange(m) / R * 24) * .7; x[a:a + m] += k[:len(x[a:a + m])]
    x += .05 * np.sin(2 * np.pi * 238 * t + 2 * np.sin(2 * np.pi * .5 * t)); return x
save('under_roll', np.tanh(ring(roll, 6.56) * 1.3), .85)
def brake(n):
    t = np.arange(n) / R; x = np.zeros(n)
    for f, g in ((2140, 1.), (2890, .55), (4310, .40), (6400, .16)): x += g * res(noise(n), f * (1), 26) / .02 * (1 + .4 * np.sin(2 * np.pi * (5.3 + f % 7) * t))
    return norm(x) * .8 + norm(band(noise(n), 900, 5200)) * .22
save('under_brake', ring(brake, 3.), .5)
n = int(1.7 * R); t = np.arange(n) / R; x = sum(np.tanh(3 * np.sin(2 * np.pi * f * t * (1 + .004 * np.sin(2 * np.pi * 5 * t)) + p)) * g for f, g, p in ((277, 1, 0), (349, .9, 1), (415, .7, 2), (554, .3, .5))); x = band(x, 200, 3200) * env(n, (0, 0), (.03, 1), (.8, .95), (1, 0)); save('under_horn', hall(x + .05 * noise(n), .4, 1.6), .9)
n = int(1.15 * R); x = norm(band(noise(n), 1500, 9000)) * env(n, (0, 0), (.02, .7), (.25, .22), (.3, 0), (1, 0)) + norm(band(noise(n), 120, 900)) * env(n, (0, 0), (.2, 0), (.3, .5), (.8, .45), (.84, 0), (1, 0)); a = int(.82 * n); m = int(.12 * R); x[a:a + m] += norm(band(noise(m), 90, 900)) * np.exp(-np.arange(m) / R * 40) * 1.3; save('under_doors', x, .7)
n = int(1.3 * R); t = np.arange(n) / R; x = np.sin(2 * np.pi * 659 * t) * np.exp(-t * 4) + np.where(t > .42, np.sin(2 * np.pi * 523 * (t - .42)) * np.exp(-np.maximum(0, t - .42) * 3.6), 0); x += .25 * np.sin(2 * np.pi * 1318 * t) * np.exp(-t * 8); save('under_chime', hall(x, .22, .8), .5)
n = int(.32 * R); x = np.zeros(n)
for a, g, f in ((0, 1, 2100), (.075, .8, 1500), (.16, .5, 900)): a = int(a * R); m = int(.09 * R); x[a:a + m] += g * (norm(band(noise(m), f * .6, f * 2.4)) * np.exp(-np.arange(m) / R * 90) + .4 * np.sin(2 * np.pi * f * np.arange(m) / R) * np.exp(-np.arange(m) / R * 60))
save('under_click', x, .7)
def gust(n): t = np.arange(n) / R; return norm(band(noise(n), 90, 520)) * (.75 + .25 * np.sin(2 * np.pi * t / 5 * 2)) + .35 * norm(res(noise(n), 310, 40)) * (.5 + .5 * np.sin(2 * np.pi * t / 5 * 3)) + .12 * norm(band(noise(n), 900, 3000))
save('under_wind', ring(gust, 5.), .7)
B = 104 / 60; step = 1 / B / 4; L = 32 * step; n = int(L * R); x = np.zeros(n + R)                         # two buckets, a pot lid, and hands that have done it since nine
def hit(at, kind, g):
    a = int((at + rng.normal() * .004) * R) if at > 0 else 0; m = int(.42 * R); s = np.arange(m) / R; f = {'b': 92, 't': 196, 'h': 270}.get(kind, 0)
    if f: y = np.sin(2 * np.pi * f * (s + .012 * (1 - np.exp(-s * 40)))) * np.exp(-s * (13 if kind == 'b' else 20)) + .5 * norm(band(noise(m), 500, 4200)) * np.exp(-s * 95) + .3 * np.sin(2 * np.pi * f * 2.31 * s) * np.exp(-s * 30)
    else: y = sum(np.sin(2 * np.pi * q * s + q) for q in (1730, 2417, 3301, 4470)) * .16 * np.exp(-s * 17) + .3 * norm(band(noise(m), 3000, 9000)) * np.exp(-s * 80)
    x[a:a + m] += y[:len(x[a:a + m])] * g
for b in range(2):
    o = b * 16
    for i, k, g in [(0, 'b', 1), (3, 'b', .7), (6, 'b', .8), (10, 'b', .95), (4, 't', .9), (12, 't', .95), (7, 'h', .35), (9, 'h', .4), (14, 'h', .5), (15, 't', .4)] + [(i, 'c', .28 + .2 * (i % 4 == 0)) for i in range(0, 16, 2)] + ([(11, 'h', .5), (13, 't', .6), (14, 't', .7)] if b else []): hit((o + i) * step, k, g)
w = hall(x, .25, .9); y = w[:n].copy(); y += np.pad(w[n:2 * n], (0, max(0, n - len(w[n:2 * n]))))[:n]; save('under_drum', np.tanh(norm(y) * 1.5), .75)
n = int(.7 * R); x = np.zeros(n)
for a, f in ((.02, 4200), (.13, 4900), (.21, 4400), (.42, 5200), (.5, 4700)): a = int(a * R); m = int(.06 * R); s = np.arange(m) / R; x[a:a + m] += np.sin(2 * np.pi * (f * s + 5000 * s * s)) * np.sin(np.pi * np.arange(m) / m) ** 2
save('under_rat', x + .02 * noise(n), .35); print('ok')

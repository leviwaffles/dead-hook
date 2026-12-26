"""The dog's voice, made from nothing: a throat that buzzes, a mouth that opens and closes over it, and breath. Writes assets/audio/dog_*.wav."""
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, lfilter
R = 44100; rng = np.random.default_rng(13)
def band(x, a, b): return sosfilt(butter(2, [a, b], 'band', fs=R, output='sos'), x)
def res(x, f, w): r = np.exp(-np.pi * w / R); c = 2 * r * np.cos(2 * np.pi * f / R); return lfilter([1 - r], [1, -c, r * r], x)
def env(n, *p): t, v = zip(*p); return np.interp(np.linspace(0, 1, n), t, v)
def buzz(f, rough=.0): f = f * (1 + rough * np.interp(np.arange(len(f)), np.arange(0, len(f) + 200, 200), rng.normal(size=len(f) // 200 + 1)[:len(np.arange(0, len(f) + 200, 200))] if len(f) // 200 + 1 >= len(np.arange(0, len(f) + 200, 200)) else rng.normal(size=len(np.arange(0, len(f) + 200, 200))))); p = np.cumsum(f) / R % 1; return np.where(p < .35, np.sin(np.pi * p / .35) ** 2, -.12 * (1 - p))
def mouth(x, fs): return sum(res(x, f, w) * g for f, w, g in fs)
def save(n, x, peak=.8): x = x / np.abs(x).max() * peak; sf.write(f'assets/audio/{n}.wav', x.astype('f4'), R, subtype='PCM_16')
def noise(n): return rng.normal(size=n)
for i, (lo, hi, L) in enumerate([(300, 560, .21), (270, 500, .25), (330, 640, .18)]):
    n = int(R * L); f = env(n, (0, lo), (.18, hi), (.45, hi * .86), (1, lo * .62)); x = buzz(f, .03) + .20 * noise(n) * env(n, (0, 1), (.2, .4), (1, .5)); sub = buzz(f * .5, .05) * .5
    y = mouth(x + sub, [(620, 150, 1.), (1250, 200, .9), (2500, 350, .45), (3700, 500, .2)]); y = np.tanh(y / np.abs(y).max() * 3.2) * env(n, (0, 0), (.035, 1), (.4, .85), (.7, .3), (1, 0)); z = np.zeros(int(R * .55)); z[:n] = y
    for d, g in ((.031, .10), (.057, .07), (.093, .05), (.151, .03)): k = int(d * R); z[k:] += z[:-k] * g                                    # the walls around
    save(f'dog_bark_{i}', z, .9)
def growl(L, loop=True):
    n = int(R * L); t = np.arange(n) / R; w = 2 * np.pi / L; f = 74 + 5 * np.sin(w * 2 * t) + 3 * np.sin(w * 5 * t + 1); f *= round(f.mean() * L) / (f.mean() * L); am = .62 + .38 * np.sin(2 * np.pi * np.cumsum(np.full(n, round(27 * L) / L)) / R) + .1 * np.sin(w * 7 * t); x = buzz(f) * am + .10 * noise(n) * am
    y = mouth(np.concatenate([x, x]), [(300, 110, 1.), (620, 160, .7), (1400, 300, .25), (2600, 500, .10)])[n:]; return np.tanh(y / np.abs(y).max() * 2.2)
save('dog_growl', growl(2.6), .7); g = growl(.7); save('dog_growl_short', g * env(len(g), (0, 0), (.15, 1), (.7, .8), (1, 0)), .7)
n = int(R * .75); f = env(n, (0, 720), (.25, 1050), (.6, 900), (1, 640)); y = mouth(buzz(f, .01) + .05 * noise(n), [(950, 160, 1.), (1900, 260, .4), (3300, 500, .15)]) * env(n, (0, 0), (.15, 1), (.6, .7), (1, 0)); save('dog_whine', y, .6)
L = 1.64; n = int(R * L); y = np.zeros(n)                                                                                                       # panting, out and in
for i in range(8): a = int(i * L / 8 * R); m = int(R * L / 8 * .8); o = i % 2 == 0; b = band(noise(m), 700 if o else 1500, 2600 if o else 4500) * env(m, (0, 0), (.3, 1), (1, 0)); y[a:a + m] += b / np.abs(b).max() * (1 if o else .55)
save('dog_pant', y, .5)
n = int(R * 1.1); y = np.zeros(n)
for i in range(5): a = int((.05 + i * .19 + rng.uniform(0, .03)) * R); m = int(.09 * R); b = band(noise(m), 1800, 7000) * env(m, (0, 0), (.4, 1), (1, 0)); y[a:a + m] += b[:len(y[a:a + m])]
save('dog_sniff', y, .5)
n = int(R * 1.35); y = np.zeros(n)                                                                                                             # ears slapping, water flying
for i in range(24): a = int((.04 + i * .049) * R); m = int(.05 * R); b = band(noise(m), 350, 1800) * np.exp(-np.arange(m) / R * 70) * np.sin(np.pi * min(1, (i + 1) / 7) / 2) * min(1, (24 - i) / 6); y[a:a + m] += b[:len(y[a:a + m])]
y += band(noise(n), 4000, 11000) * env(n, (0, 0), (.3, .22), (.8, .10), (1, 0)); save('dog_shake', y, .6)
n = int(R * 3.2); y = np.zeros(n)
for i in range(15): a = int((.05 + i * .2 + rng.uniform(0, .05)) * R); m = int(.10 * R); b = band(noise(m), 500, 3200) * np.exp(-np.arange(m) / R * 45) + band(noise(m), 200, 700) * env(m, (0, 0), (.6, .7), (1, 0)); y[a:a + m] += b[:len(y[a:a + m])] * rng.uniform(.5, 1)
save('dog_eat', y, .55); print('ok')

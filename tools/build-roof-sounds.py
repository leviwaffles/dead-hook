"""The fire in the barrel and the grill on the roof, and the big switch, made from noise. Nothing is downloaded. Writes assets/audio/{fire,sizzle,breaker}.wav"""
import numpy as np, wave
R = 32000; r = np.random.default_rng(7)
def band(x, lo, hi):
    f = np.fft.rfft(x); q = np.fft.rfftfreq(len(x), 1 / R); f[(q < lo) | (q > hi)] = 0; return np.fft.irfft(f, len(x))
def loop(x, n):                                       # the end runs into the beginning
    k = len(x) - n; w = np.linspace(0, 1, k); y = x[:n].copy(); y[:k] = y[:k] * np.sqrt(w) + x[n:] * np.sqrt(1 - w); return y
def save(name, x, peak=.8):
    x = x / np.abs(x).max() * peak
    with wave.open(f'assets/audio/{name}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype('<i2').tobytes())
def pops(n, rate, lo, hi, loud):
    x = np.zeros(n)
    for at in r.integers(0, n - 2000, int(rate * n / R)):
        k = r.integers(60, 900); x[at:at + k] += r.normal(size=k) * np.exp(-np.arange(k) / (k * .22)) * r.pareto(2.2) * loud
    return band(x, lo, hi)
n = R * 9; t = np.arange(n) / R
slow = 1 + .35 * band(r.normal(size=n), .2, 3) / band(r.normal(size=n), .2, 3).std() * .5
save('fire', loop(band(r.normal(size=n), 40, 420) * slow * 1.5 + band(r.normal(size=n), 400, 2200) * .22 * slow + np.clip(pops(n, 16, 700, 9000, 1.1), -3, 3), R * 8), .7)
n = R * 5
save('sizzle', loop(band(r.normal(size=n), 2600, 12000) * (1 + .25 * np.sin(np.arange(n) / R * 5)) * .5 + np.clip(pops(n, 60, 1800, 11000, .5), -2, 2), int(R * 4.5)), .5)
n = int(R * 1.7); t = np.arange(n) / R                # a lever as heavy as a leg: metal on metal, then the box it is bolted to
x = np.zeros(n)
for at, loud in ((.0, .35), (.16, 1.)):
    i = int(at * R); q = t[:n - i]
    for f, d, a in ((58, 9, 1.2), (94, 11, .8), (212, 16, .5), (431, 20, .35), (873, 26, .22), (1540, 34, .14)): x[i:] += np.sin(2 * np.pi * f * q) * np.exp(-q * d) * a * loud
    x[i:] += band(r.normal(size=n - i), 90, 5000) * np.exp(-q * 60) * 2.2 * loud
save('breaker', x, .9)

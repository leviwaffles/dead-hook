"""Cuts seamless engine loops out of CC0 recordings (.cache/dl/fs, listed in ASSETS.md). Run with .cache/ttsenv from the project root."""
import numpy as np, soundfile as sf, glob
from scipy.signal import resample_poly, butter, sosfiltfilt
SR = 44100
def track(x, win=8192, hop=1024, fl=60., fh=2500., bpo=240):
    """Pitch of each moment relative to the whole: log-frequency spectra lined up with their average."""
    pad = np.pad(x, win // 2, 'reflect'); w = np.hanning(win); lf = fl * 2**(np.arange(int(np.log2(fh / fl) * bpo)) / bpo); q = np.fft.rfftfreq(win * 4, 1 / SR); k = np.ones(121) / 121; L = []
    for i in range(0, len(x), hop): l = np.interp(lf, q, np.log(np.abs(np.fft.rfft(pad[i:i + win] * w, win * 4)) + 1e-3)); L.append(l - np.convolve(l, k, 'same'))
    def shift(a, b, m): return max((np.dot(a[max(0, -s):len(a) - max(0, s)], b[max(0, s):len(b) - max(0, -s)]) / (len(a) - abs(s)), s) for s in range(-m, m + 1))[1]
    p = np.zeros(len(L))
    for i in range(1, len(L)): p[i] = np.median([p[i - j] + shift(L[i - j], L[i], 6 + 6 * j) for j in (1, 2, 3, 5, 8) if i >= j])
    p -= np.median(p); p = np.convolve(np.pad(p, 3, 'edge'), np.hanning(9)[1:-1] / np.hanning(9).sum(), 'valid'); return np.arange(len(L)) * hop, 2**(p / bpo)
def steady(x):
    """Plays every moment faster or slower so the engine holds one speed. Without this a loop revs each time it comes round."""
    for _ in range(4):
        t, p = track(x); r = np.interp(np.arange(len(x)), t, p); at = np.cumsum(r); y = np.arange(int(at[-1])); x = np.interp(np.interp(y, at, np.arange(len(x))), np.arange(len(x)), x)
    return x
def turns(x, guess):
    """Turns a minute, from how often the sound repeats itself over many engine cycles."""
    y = x[:int(1.1 * SR)]; n = len(y); f = np.fft.rfft(y, n * 2); a = np.fft.irfft(np.abs(f)**2)[:n]; a = a / a[0] / (1 - np.arange(n) / n + .02); cyc = lambda r: 120. / r * SR; best = (-9, guess)
    for r in guess * np.linspace(.88, 1.12, 481): k = [int(round(cyc(r) * j)) for j in range(1, 9) if cyc(r) * j < n * .8]; best = max(best, (float(np.mean(a[k])), r))
    return best
def cut(fid, a, b, speed=1.):
    x, r = sf.read(glob.glob(f'.cache/dl/fs/{fid}_*.ogg')[0]); x = x.mean(1) if x.ndim > 1 else x; x = x[int(a * r):int(b * r)]
    return resample_poly(x, SR, round(r * speed)) if r * speed != SR else x
def even(x):  # take out slow swells, so the loop doesn't pulse
    e = np.sqrt(sosfiltfilt(butter(2, 2.5, 'low', fs=SR, output='sos'), x**2).clip(1e-9)); return x / (e / e.mean())**.8
def loop(x):  # cut where the wave best lines up with its own beginning, then cross-fade
    x = sosfiltfilt(butter(2, 30, 'high', fs=SR, output='sos'), even(x)); n = int(.22 * SR); h = x[:n]; lo = int(len(x) * .62); best = max(range(lo, len(x) - n, 12), key=lambda i: float(np.dot(x[i:i + n], h)) / np.linalg.norm(x[i:i + n]))
    w = np.linspace(0, 1, n); y = x[:best].copy(); c = float(np.dot(x[best:best + n], h) / np.linalg.norm(x[best:best + n]) / np.linalg.norm(h)); g = 1 / np.sqrt(w**2 + (1 - w)**2 + 2 * w * (1 - w) * max(c, 0)); y[:n] = (h * w + x[best:best + n] * (1 - w)) * g; return y, c
def marks(x, T, tol=.05):
    """Where each engine cycle begins, found by matching every cycle with the one before it."""
    y = sosfiltfilt(butter(2, [35, 900], 'band', fs=SR, output='sos'), x); M = [0]; C = []; t = T
    while M[-1] + 2.3 * t < len(y):
        i = M[-1]; w = int(t); a = y[i:i + w]; best = (-9, int(t))
        for l in range(int(t * (1 - tol)), int(t * (1 + tol)) + 1):
            b = y[i + l:i + l + w]
            if len(b) == w: best = max(best, (float(np.dot(a, b) / np.sqrt(np.dot(a, a) * np.dot(b, b) + 1e-12)), l))
        C.append(best[0]); M.append(i + best[1]); t = .7 * t + .3 * best[1]
    return np.array(M), float(np.median(C))
def cycles(x, rpm):
    """A loop of whole engine cycles, every one stretched to the same length, so the engine holds one speed exactly."""
    M, c = marks(x, 120 / rpm * SR); T = int(round(120 / rpm * SR)); n = len(M) - 1
    y = np.concatenate([np.interp(np.linspace(M[i], M[i + 1], T, endpoint=False), np.arange(len(x)), x) for i in range(n)]); y = even(y)
    f = T; w = np.linspace(0, 1, f); body = y[:-f].copy(); body[:f] = y[:f] * np.sqrt(w) + y[-f:] * np.sqrt(1 - w); return body, c  # the last cycle fades into the first
def tame(y):  # level out single loud bangs, which would beat time as the loop comes round
    return np.tanh(y / np.sqrt((y**2).mean()) * .42) / .42
L = {  # name: recording, from, to, engine speed
    'v8_idle': (680686, 1.6, 9.6, 750), 'v8_low': (213977, 18.4, 23.4, 1336), 'v8_high': (432508, 114.0, 117.5, 3570),
    'four_idle': (141459, 2.2, 6.6, 1170), 'four_low': (141459, 7.6, 11.4, 1560), 'four_high': (141459, 34.3, 39.2, 3817),
    'sport_idle': (585215, .2, 8., 850), 'sport_low': (585215, 4.8, 7.4, 1696), 'sport_high': (585215, 14.1, 15.7, 2580),
    'diesel_idle': (443319, 2.8, 11.6, 820), 'diesel_low': (443319, 19.7, 26.2, 1400, 1.7), 'diesel_high': (443319, 13.4, 17.8, 2050, 2.5)}
for n, a in L.items():
    x = steady(even(cut(a[0], a[1], a[2], a[4] if len(a) > 4 else 1.))); g = turns(x, a[3]); y, c = cycles(x, g[1]); y = sosfiltfilt(butter(2, 30, 'high', fs=SR, output='sos'), np.tile(y, 3))[len(y):2 * len(y)]
    y = tame(y); y = y / np.sqrt((y**2).mean()) * .16; y = np.tanh(y * 1.1) / 1.1; sf.write(f'assets/audio/engine_{n}.wav', y.astype(np.float32), SR, subtype='PCM_16'); print(n, round(len(y) / SR, 2), 's, turns', round(g[1]), 'cycle match', round(c, 2), 'peak', round(np.abs(y).max(), 2))

"""Cuts seamless engine loops out of CC0 recordings (.cache/dl/fs, listed in ASSETS.md). Run with .cache/ttsenv from the project root."""
import numpy as np, soundfile as sf, glob
from scipy.signal import resample_poly, butter, sosfiltfilt
SR = 44100
def cut(fid, a, b, speed=1.):
    x, r = sf.read(glob.glob(f'.cache/dl/fs/{fid}_*.ogg')[0]); x = x.mean(1) if x.ndim > 1 else x; x = x[int(a * r):int(b * r)]
    return resample_poly(x, SR, round(r * speed)) if r * speed != SR else x
def even(x):  # take out slow swells, so the loop doesn't pulse
    e = np.sqrt(sosfiltfilt(butter(2, 2.5, 'low', fs=SR, output='sos'), x**2).clip(1e-9)); return x / (e / e.mean())**.8
def loop(x):  # cut where the wave best lines up with its own beginning, then cross-fade
    x = sosfiltfilt(butter(2, 30, 'high', fs=SR, output='sos'), even(x)); n = int(.22 * SR); h = x[:n]; lo = int(len(x) * .62); best = max(range(lo, len(x) - n, 12), key=lambda i: float(np.dot(x[i:i + n], h)) / np.linalg.norm(x[i:i + n]))
    w = np.linspace(0, 1, n); y = x[:best].copy(); c = float(np.dot(x[best:best + n], h) / np.linalg.norm(x[best:best + n]) / np.linalg.norm(h)); g = 1 / np.sqrt(w**2 + (1 - w)**2 + 2 * w * (1 - w) * max(c, 0)); y[:n] = (h * w + x[best:best + n] * (1 - w)) * g; return y, c
L = {  # name: recording, from, to, speed
    'v8_idle': (432508, 3.2, 12.), 'v8_low': (432508, 99., 103.2), 'v8_high': (432508, 112.5, 114.3),
    'four_idle': (141459, 2.2, 6.6), 'four_low': (141459, 7.6, 11.4), 'four_high': (141459, 34.3, 39.2),
    'sport_idle': (585215, .2, 8.), 'sport_low': (585215, 12.3, 14.3), 'sport_high': (585215, 14.1, 15.7),
    'diesel_idle': (443319, 2.8, 11.6), 'diesel_low': (443319, 19.7, 26.2, 1.7), 'diesel_high': (443319, 13.4, 17.8, 2.5)}
for n, a in L.items():
    y, c = loop(cut(*a)); y = y / np.sqrt((y**2).mean()) * .16; y = np.tanh(y * 1.1) / 1.1; sf.write(f'assets/audio/engine_{n}.wav', y.astype(np.float32), SR, subtype='PCM_16')
    f = np.abs(np.fft.rfft(y * np.hanning(len(y)))); q = np.fft.rfftfreq(len(y), 1 / SR); print(n, round(len(y) / SR, 2), 's splice', round(c, 2), 'peak', round(np.abs(y).max(), 2), 'strongest', [round(q[i]) for i in np.argsort(f)[-4:][::-1]])

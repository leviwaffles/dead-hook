"""Cuts recorded human sounds (all CC0, listed in ASSETS.md) into the game's short clips. Run with .cache/ttsenv from the project root.
Sources are Freesound recordings by number, fetched from the FSD50K copy into .cache/dl/fsd/wav."""
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, resample_poly
SRC = '.cache/dl/fsd/wav/%d.wav'; OUT = 'assets/audio/'; SR = 44100
def cut(n, at=0., length=9., pitch=1., fade=.09, rms=.17, low=90):
    x, sr = sf.read(SRC % n, always_2d=True); x = x.mean(1); x = x[int(max(0, at - .02) * sr):int((at + length + .03) * sr)]
    x = resample_poly(x, 1000, round(1000 * pitch * sr / SR)) if abs(pitch * sr / SR - 1) > .004 else x
    x = sosfilt(butter(2, low, 'high', fs=SR, output='sos'), x); a = np.abs(x) > .03 * np.abs(x).max(); i = np.argmax(a); j = len(x) - np.argmax(a[::-1]); x = x[max(0, i - 200):j + 600]
    f = min(len(x) // 2, int(fade * SR)); x[-f:] *= np.linspace(1, 0, f) ** 1.5; x[:120] *= np.linspace(0, 1, 120)
    h = 2048; loud = max(np.sqrt((x[k:k + h] ** 2).mean()) for k in range(0, max(1, len(x) - h), h // 2)); return np.tanh(x / (loud + 1e-9) * rms * 1.9) / 1.15
def save(name, *a, **k): x = cut(*a, **k); sf.write(OUT + name + '.wav', x.astype(np.float32), SR, subtype='PCM_16'); print(f'{name:12} {len(x) / SR:.2f}s')
# men, on top of the grunts there already: two more cries of pain for each of the four voices, and what they shout when they run
for v, p in enumerate([1., .93, 1.06, .97]):
    for i, q in enumerate([[(50924, 0, .35), (416538, .08, .34)], [(416537, .08, .55), (332451, .14, .42)], [(416545, .02, .60), (344415, .12, .36)], [(249791, .42, .62), (50924, 0, .35)]][v]): save(f'hurt_{v}_{4 + i}', *q, pitch=p)
for i, q in enumerate([(396799, 0, 1.3), (249791, .42, 1.1), (345450, .08, 1.3), (398007, .24, 1.3)]): save(f'fall_{i}_2', *q, fade=.35)
for i, q in enumerate([(243380, .34, 1.5), (178313, 1.02, 1.7), (156510, .04, 1.0), (259675, 0, 1.2), (220311, .18, 1.0), (422724, .20, .32)]): save(f'fear_m_{i}', *q, fade=.25)
# three women
W = {4: {'hurt': [(252231, .04, .22), (343878, .04, .46), (344047, .04, .7), (344051, .04, .58), (343966, .06, .46)], 'fall': [(343918, .02, 1.1), (343918, 1.32, .62)]},
     5: {'hurt': [(384213, .70, .40), (384213, 17.52, .5), (169810, 5.76, .5), (384213, 24.38, .5), (384213, 15.96, .2)], 'fall': [(169811, .36, 1.1), (384213, 1.96, 1.2)]},
     6: {'hurt': [(331907, 4.04, .40), (377738, .62, .22), (377738, 1.64, .57), (331907, 7.36, .55), (331907, 12.78, .43)], 'fall': [(220814, .02, .7), (222537, .02, 1.2)]}}
for v, k in W.items():
    for kind, l in k.items():
        for i, q in enumerate(l): save(f'{kind}_{v}_{i}', *q, fade=.09 if kind == 'hurt' else .3)
for i, q in enumerate([(169810, .36, 1.4), (222584, 0, 1.9), (220312, .10, 1.8), (343952, .10, 1.2), (384213, 10.94, 1.4), (343965, .26, 1.6)]): save(f'fear_w_{i}', *q, fade=.3)
for i, q in enumerate([(344407, .18, .24), (344416, .22, .34), (401333, .30, .50)]): save(f'gasp_m_{i}', *q, rms=.10)
for i, q in enumerate([(343878, .04, .46), (414213, .50, .32)]): save(f'gasp_w_{i}', *q, rms=.10)
for i, q in enumerate([(166943, 3.8, .60), (166943, 4.96, 1.75), (166943, 0, .52)]): save(f'moan_{3 + i}', *q, fade=.3, rms=.12)
# the people round a fight
for i, q in enumerate([(333404, .1, 3.3), (333421, .14, 3.1), (333405, .02, 4.5)]): save(f'crowd_cheer_{i}', *q, fade=1.2, rms=.14)
for i, q in enumerate([(333391, .14, 3.4), (333392, .06, 3.4)]): save(f'crowd_boo_{i}', *q, fade=1.2, rms=.13)
for i, q in enumerate([(324895, .84, .9), (324895, 3.44, .7)]): save(f'crowd_gasp_{i}', *q, fade=.3, rms=.13)
def loop(name, n, at, length, rms):
    x, sr = sf.read(SRC % n, always_2d=True); x = x.mean(1)[int(at * sr):int((at + length) * sr)]; f = int(.8 * sr); r = np.sqrt(np.linspace(0, 1, f)); x[:f] = x[:f] * r + x[-f:] * r[::-1]; x = x[:-f]
    x = sosfilt(butter(2, 120, 'high', fs=sr, output='sos'), np.concatenate([x, x]))[len(x):]; x = np.tanh(x / np.sqrt((x ** 2).mean()) * rms); sf.write(OUT + name + '.ogg', x.astype(np.float32), sr, format='OGG', subtype='VORBIS'); print(name, len(x) / sr)
loop('crowd_fight', 316640, .1, 11.9, .12)

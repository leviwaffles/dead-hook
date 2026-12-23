"""Turns the CC0 songs in .cache/dl/oga (listed in ASSETS.md) into the car radio's records: mono, equal loudness, small files. Run with .cache/ttsenv from the project root."""
import numpy as np, soundfile as sf, glob
from scipy.signal import resample_poly
SR = 32000
S = {'nite': ['chill-lofi-inspired/ChillLofi.ogg', 'lofi-hip-hop/*.ogg', 'funky-hip-hop-lofi-jam/CVP701Jam_0.ogg', 'lofi-hip-hop-loop/*.ogg', 'piano-hip-hop-tune/*.ogg'],
     'blue': ['jazzy-blues/*.mp3', 'jazz-slower/*.wav', 'coffee-house-bump/*.wav', 'blue-intermission/*.ogg', 'once-in-a-while/*.mp3'],
     'fuse': ['funked-up/*.mp3', 'wednesday-night-funk-fusion/*.ogg', 'done-rock-and-jazz/Done (Rock*', 'basically-not-fusion-jazz/*.ogg', 'acid-detective/*.mp3']}
for st, fs in S.items():
    for i, f in enumerate(fs):
        x, r = sf.read(glob.glob('.cache/dl/oga/' + f)[0]); x = x.mean(1) if x.ndim > 1 else x; x = resample_poly(x, SR, r)
        a = np.abs(x) > .004; x = x[np.argmax(a):len(x) - np.argmax(a[::-1])]; w = SR // 2; e = np.array([np.sqrt((x[j:j + w]**2).mean()) for j in range(0, len(x) - w, w)]); x = np.tanh(x / np.percentile(e, 75) * .15 * 1.1) / 1.1
        n = SR // 50; x[:n] *= np.linspace(0, 1, n); x[-SR:] *= np.linspace(1, 0, SR)
        with sf.SoundFile(f'assets/audio/radio/{st}_{i}.ogg', 'w', SR, 1, format='OGG', subtype='VORBIS', compression_level=.65) as o:
            for j in range(0, len(x), 4096): o.write(x[j:j + 4096].astype(np.float32))
        print(st, i, f, round(len(x) / SR), 's')

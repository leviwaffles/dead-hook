"""Speaks every line of dialogue with the open Kokoro voice model (Apache 2.0). Run with .cache/ttsenv from the project root.
Writes assets/voice/<first 12 of md5 of "speaker|line">.ogg; the game looks a line up by the same name, so a changed line only needs this run again."""
import re, os, sys, glob, hashlib, numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, resample_poly
OUT = 'assets/voice'; os.makedirs(OUT, exist_ok=True)
CAST = {  # speaker: voice, speed, pitch (below 1 is deeper)
    'SAL': ('am_onyx', .92, .93), 'NICK': ('am_michael', 1.0, .97), 'DANNY': ('am_puck', 1.06, 1.02), 'BUYER': ('am_eric', 1., 1.), 'MAN': ('am_liam', 1., .96),
    'FOREMAN': ('am_fenrir', 1.02, .94), 'BAGMAN': ('am_adam', 1., .95), "COSTA'S MAN": ('am_echo', .96, .90), "SAL'S MAN": ('am_adam', .98, .92), 'OWNER': ('am_liam', 1.1, 1.), 'RADIO': ('am_fenrir', 1.12, 1.),
    'DJ0': ('am_echo', .96, .93), 'DJ1': ('bm_george', .92, .95), 'DJ2': ('am_puck', 1.08, .96)}
MEN = [('am_liam', 1.08, 1.), ('am_eric', 1.08, .95), ('am_fenrir', 1.08, 1.), ('am_adam', 1.05, 1.03)]; WOMEN = [('af_sarah', 1.08, 1.), ('af_nova', 1.08, .98), ('af_kore', 1.06, 1.)]
STR = r'"((?:[^"\\]|\\.)*)"'
def text(f): return open(f, encoding='utf8').read()
lines = set()
for f in ['scripts/story/nights.gd', 'scripts/story/mission.gd']:
    for who, t in re.findall(r'\[' + r'"([A-Z][A-Z\' ]+)", ' + STR, text(f)):
        if who in CAST: lines.add((who, t))
    for a, b in re.findall(r'"([A-Z][A-Z\' ]+)", ' + STR + r'(?= if )', text(f)): lines.add((a, b)) if a in CAST else 0
lines.add(('NICK', "I'm losing him."))
npc = text('scripts/people/npc.gd'); block = npc[npc.index('const LINES'):npc.index('\n}', npc.index('const LINES'))]
for key, body in re.findall(r'"(\w+)": \[(.*?)\],\n', block + '\n', re.S):
    for t in re.findall(STR, body): lines |= {("COSTA'S MAN", t)} if key == 'costa' else {('m', t), ('f', t)}
ev = text('scripts/story/events.gd'); talk = ev[ev.index('const TALK'):ev.index('\n}', ev.index('const TALK'))]
for t in re.findall(STR, talk) + re.findall(r'speak\([^,]+, ' + STR, ev):
    if len(t) > 7: lines |= {('m', t), ('f', t)}
lines.add(('m', "I'm not going back!"))
dj = text('assets/audio/radio/announcer.txt')
for l in dj.splitlines():
    if l and l[0] in '012': lines.add(('DJ' + l[0], l[2:].strip()))
lines = {(w, t.replace('\\"', '"')) for w, t in lines if '%' not in t}
name = lambda w, t: hashlib.md5(f'{w}|{t}'.encode()).hexdigest()[:12]
want = {name(w, t): (w, t) for w, t in lines}
for f in glob.glob(f'{OUT}/*.ogg'):
    if os.path.basename(f)[:-4] not in want: os.remove(f); os.path.exists(f + '.import') and os.remove(f + '.import')
todo = [(n, w, t) for n, (w, t) in sorted(want.items()) if not os.path.exists(f'{OUT}/{n}.ogg')]
print(len(want), 'lines,', len(todo), 'to speak', flush=True)
part, parts = (int(a) for a in (sys.argv[1:3] or (0, 1)))
import onnxruntime as ort; from kokoro_onnx import Kokoro
o = ort.SessionOptions(); o.intra_op_num_threads = 3
k = Kokoro.from_session(ort.InferenceSession('.cache/dl/kokoro/kokoro-v1.0.fp16.onnx', o, providers=['CPUExecutionProvider']), '.cache/dl/kokoro/voices-v1.0.bin')
for i, (n, w, t) in enumerate(todo):
    if i % parts != part: continue
    h = int(n, 16); v, sp, pitch = CAST[w] if w in CAST else (MEN if w == 'm' else WOMEN)[h % (4 if w == 'm' else 3)]
    x, sr = k.create(t, voice=v, speed=sp / pitch, lang='en-gb' if v[0] == 'b' else 'en-us')
    x = resample_poly(x, 100, round(100 * pitch)); a = np.abs(x) > .01; i0, i1 = np.argmax(a), len(x) - np.argmax(a[::-1]); x = x[max(0, i0 - 480):i1 + 2400]
    x = sosfilt(butter(2, 75, 'high', fs=sr, output='sos'), x); x = np.tanh(x / (np.sqrt((x**2).mean()) + 1e-9) * .16 * 1.2) / 1.05; x[-1200:] *= np.linspace(1, 0, 1200)
    sf.write(f'{OUT}/{n}.ogg', x.astype(np.float32), sr, format='OGG', subtype='VORBIS')
print('done', part)

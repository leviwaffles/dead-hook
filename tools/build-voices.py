"""Speaks every line of dialogue with the open Chatterbox model (MIT) in the voices of people who gave a recording for it:
CC0 voice donations and American speakers of the VCTK corpus (CC BY 4.0), both listed in ASSETS.md. Run with .cache/cbenv from the project root.
Every take is written down again by a speech recogniser, and a take that lost or added words is spoken once more.
Writes assets/voice/<first 12 of md5 of "speaker|line">.ogg; the game looks a line up by the same name, so a changed line only needs this run again."""
import re, os, sys, glob, hashlib, difflib, time, numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, resample_poly
OUT = 'assets/voice'; os.makedirs(OUT, exist_ok=True); REF = '.cache/dl/ref/%s.wav'
CAST = {  # speaker: reference recording, pitch (below 1 is deeper), how much feeling, how closely it keeps to the pace of the reference
    'SAL': ('p360', .92, .55, .5), 'NICK': ('p334', .98, .5, .5), 'DANNY': ('Jimmy', 1.03, .7, .4), 'BUYER': ('p311', 1., .5, .5), 'MAN': ('Nick', 1., .6, .4),
    'FOREMAN': ('p345', .95, .7, .4), 'BAGMAN': ('Jeremy_Q', .98, .6, .45), "COSTA'S MAN": ('Greggy', .93, .6, .4), "SAL'S MAN": ('Jeremy_Q', .94, .6, .4), 'OWNER': ('Jeffrey', 1., .85, .3), 'RADIO': ('p345', 1.02, .6, .4),
    'DJ0': ('p311', .95, .45, .5), 'DJ1': ('Greggy', .97, .4, .5), 'DJ2': ('Jeffrey', 1.04, .9, .3)}
MEN = [('p334', 1.02, .9, .3), ('Nick', .96, .9, .3), ('Jimmy', .98, .9, .3), ('p345', 1., .9, .3), ('p360', 1.03, .9, .3)]; WOMEN = [('p297', 1., .9, .3), ('p306', 1., .9, .3), ('p361', .98, .9, .3), ('Hannah', 1., .8, .35)]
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
if '--try' in sys.argv: todo = [q for q in todo if q[1] in CAST][:0] + [next(q for q in todo if q[1] == w) for w in list(CAST) + ['m', 'f']]; OUT = '.cache/try'; os.makedirs(OUT, exist_ok=True)
import torch; torch.set_num_threads(3)
from chatterbox.tts import ChatterboxTTS
from faster_whisper import WhisperModel
ear = WhisperModel('.cache/dl/whisper', device='cpu', compute_type='int8', cpu_threads=3)
tts = ChatterboxTTS.from_local('.cache/dl/cb', 'cuda'); SR = tts.sr
plain = lambda t: re.sub(r'[^a-z0-9 ]', '', t.lower().replace('-', ' ')).split()
def heard(x):
    s, _ = ear.transcribe(resample_poly(x, 16000, SR).astype(np.float32), language='en', beam_size=1); return ' '.join(q.text.strip() for q in s)
started = time.time()
for i, (n, w, t) in enumerate(sorted(todo, key=lambda q: q[1])):
    h = int(n, 16); ref, pitch, feel, cfg = CAST[w] if w in CAST else (MEN if w == 'm' else WOMEN)[h % len(MEN if w == 'm' else WOMEN)]
    best = None
    for go in range(4):
        torch.manual_seed(h % 99991 + go); x = tts.generate(t, audio_prompt_path=REF % ref, exaggeration=feel - .1 * go, cfg_weight=cfg, temperature=.75).squeeze().cpu().numpy()
        said = heard(x); a, b = ''.join(plain(t)), ''.join(plain(said)); same = difflib.SequenceMatcher(None, a, b).ratio(); slow = len(x) / SR / (.9 + len(t) * .085); score = same - max(0., slow - 1.) * .5
        if best is None or score > best[0]: best = (score, x, said)
        if score > .93: break
    score, x, said = best; x = resample_poly(x, 100, round(100 * pitch))
    a = np.abs(x) > .02; i0, i1 = np.argmax(a), len(x) - np.argmax(a[::-1]); x = x[max(0, i0 - 480):i1 + 2400]
    x = sosfilt(butter(2, 75, 'high', fs=SR, output='sos'), x); x = np.tanh(x / (np.sqrt((x**2).mean()) + 1e-9) * .16 * 1.2) / 1.05; x[-1200:] *= np.linspace(1, 0, 1200)
    sf.write(f'{OUT}/{n}.ogg', x.astype(np.float32), SR, format='OGG', subtype='VORBIS')
    print(f'{i + 1}/{len(todo)} {time.time() - started:.0f}s {score:.2f} {len(x) / SR:.1f}s {w} | {t}' + ('' if score > .9 else f'  >> {said}'), flush=True)
print('done')

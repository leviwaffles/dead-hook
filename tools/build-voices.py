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
    'COSTA': ('p311', .90, .35, .55), 'RUTH': ('p361', .97, .45, .5), 'DRIVER': ('Nick', .97, .65, .4), 'MESSENGER': ('Jeffrey', 1.03, .7, .35), 'GUARD': ('p345', 1.0, .6, .4), 'OLD GUARD': ('p360', .97, .4, .5),
    'DUTCH': ('Greggy', .88, .5, .45), 'WALTER': ('Jeffrey', .92, .6, .4), 'PHIL': ('Jimmy', .96, .8, .35), 'BIG STEVE': ('p360', .86, .5, .5), 'BAKER': ('Jeremy_Q', 1.0, .5, .4), 'ACCOUNTANT': ('Jeffrey', 1.06, .5, .4),
    'WAITRESS': ('p306', 1., .5, .5), 'WOMAN': ('p297', 1., .7, .4), 'LAUNDRY LADY': ('Hannah', .96, .5, .45), 'NURSE': ('p297', 1.03, .6, .4), 'DOCTOR': ('p345', .97, .35, .5), 'DENTIST': ('p311', 1.04, .7, .4), 'JUDGE': ('p360', .90, .3, .55),
    "WIFE'S MAN": ('Greggy', .97, .7, .4), 'BARMAN': ('Nick', .93, .4, .5), 'ORLO': ('Jeremy_Q', .92, .5, .45), 'LUCKY': ('Jimmy', 1.0, .9, .3), 'SHOPKEEPER': ('Jeremy_Q', 1.02, .55, .4), 'ROBBER': ('p345', 1.03, .9, .3), 'RIVAL': ('Greggy', .95, .6, .4),
    'OFFICER': ('p345', .97, .4, .5), 'SERGEANT': ('p360', .95, .45, .5), 'DETECTIVE': ('Greggy', .98, .4, .5), 'CLERK': ('Jeremy_Q', .97, .4, .5), 'CRANE MAN': ('Jeffrey', .90, .45, .5), 'MAN WITH A PLAN': ('Nick', .95, .4, .5), 'MAN IN A HURRY': ('Jeffrey', 1.02, .7, .3), 'LOADER': ('Greggy', 1.0, .45, .45), 'DISPATCHER': ('p334', .94, .4, .5), 'WIDOWER': ('p360', .96, .35, .55),
    'LAWYER': ('p311', .98, .4, .5), 'LANDLORD': ('Jeremy_Q', .96, .6, .4), 'BROKER': ('Jeffrey', .98, .5, .4), 'IMPORTER': ('Greggy', .94, .4, .5), 'DJ0': ('p311', .95, .45, .5), 'DJ1': ('Greggy', .97, .4, .5), 'DJ2': ('Jeffrey', 1.04, .9, .3)}
MEN = [('p334', 1.02, .9, .3), ('Nick', .96, .9, .3), ('Jimmy', .98, .9, .3), ('p345', 1., .9, .3), ('p360', 1.03, .9, .3)]; WOMEN = [('p297', 1., .9, .3), ('p306', 1., .9, .3), ('p361', .98, .9, .3), ('Hannah', 1., .8, .35)]
STR = r'"((?:[^"\\]|\\.)*)"'
def text(f): return open(f, encoding='utf8').read()
lines = set()
nobody = set()
for f in sorted(glob.glob('scripts/story/*.gd') + glob.glob('scripts/crimes/*.gd')):
    for who, t in re.findall(r'\[' + r'"([A-Z][A-Z\' ]+)", ' + STR, text(f)):
        if who in CAST: lines.add((who, t))
        elif '%' not in t and len(t) > 5: nobody.add(who)
    for who, t in re.findall(r'"who": "([A-Z][A-Z\' ]+)", "say": ' + STR, text(f)): lines.add((who, t))          # a crew that turns up
    for who, body in re.findall(r'"who": "([A-Z][A-Z\' ]+)", "look": \[[^{]*\{[^}]*\}\], (?:"ask": "[^"]*", )?"lines": \[(.*?)\]', text(f)): lines |= {(who, t) for t in re.findall(STR, body)}  # shopkeepers
    for t, who in re.findall(r'"line": ' + STR + r', "who": "([A-Z ]+)"', text(f)): lines.add((who, t))
    for t, who in re.findall(r'shout\([^,]+, ' + STR + r', [\d.]+, "([A-Z][A-Z\' ]+)"\)', text(f)): lines.add((who, t))
    for body, who in re.findall(r'shout\([^,]+, \[(.*?)\]\.pick_random\(\), [\d.]+, "([A-Z][A-Z\' ]+)"\)', text(f)): lines |= {(who, t) for t in re.findall(STR, body)}
    for a, b in re.findall(r'"([A-Z][A-Z\' ]+)", ' + STR + r'(?= if )', text(f)): lines.add((a, b)) if a in CAST else 0
lines.add(('NICK', "I'm losing him."))
for t in re.findall(STR, re.search(r'const SAY := \{(.*?)\n\}', text('scripts/crimes/protection.gd'), re.S)[1]): lines |= {('SHOPKEEPER', t)} if len(t) > 8 else set()
scam = text('scripts/crimes/scam.gd')
for body in re.findall(r'"say": \[(.*?)\]', scam): lines |= {('OWNER', t) for t in re.findall(STR, body)}
lines.add(('OWNER', re.search(r'"cop_line", ' + STR, scam)[1]))
get = text('scripts/crimes/getaway.gd')
for t in re.findall(STR, re.search(r'const DIRECTIONS := \[(.*?)\]\n', get)[1]) + re.findall(r'"come": ' + STR, get) + re.findall(r'_yell\(\[?' + STR, get) + [t for b in re.findall(r'_yell\(\[(.*?)\]', get) for t in re.findall(STR, b)]: lines.add(('ROBBER', t))
for t in re.findall(r'"say": ' + STR, text('scripts/crimes/hijack.gd')): lines.add(('NICK', t))
for f in ['chapter_two', 'chapter_three', 'chapter_four']:                                                                          # the jobs with a cast of their own
    c = text(f'scripts/story/{f}.gd')
    for q, l in re.findall(r'"names": \{(.*?)\}.*?"lines": \{(.*?)\}', c):
        names, said = dict(re.findall(r'"(\w+)": "([A-Z ]+)"', q)), dict(re.findall(r'"(\w+)": ' + STR, l)); lines |= {(names[k], t) for k, t in said.items()}
        cop = re.search(r'"cop_line": ' + STR, c); lines |= {(names['cop'], cop[1])} if cop else set()
    for q, l in re.findall(r'"names": \[(.*?)\].*?"lines": \[(.*?)\]', c): lines |= {(w, t) for w in re.findall(STR, q) for t in re.findall(STR, l)}
    for a, b in re.findall(r'"come": ' + STR + r', "again": ' + STR, c): lines |= {('WALTER', a), ('WALTER', b)}
    for t in re.findall(r'"bag_line": ' + STR, c): lines |= {(w, t) for w in ('WALTER', 'PHIL', 'BIG STEVE')}
npc = text('scripts/people/npc.gd'); block = npc[npc.index('const LINES'):npc.index('\n}', npc.index('const LINES'))]
for key, body in re.findall(r'"(\w+)": \[(.*?)\],\n', block + '\n', re.S):
    for t in re.findall(STR, body): lines |= {("COSTA'S MAN", t)} if key == 'costa' else {('OFFICER', t)} if key in ('check', 'search', 'clear') else {('m', t), ('f', t)}
ev = text('scripts/story/events.gd'); talk = ev[ev.index('const TALK'):ev.index('\n}', ev.index('const TALK'))]
for t in re.findall(STR, talk) + re.findall(r'speak\([^,]+, ' + STR, ev):
    if len(t) > 7: lines |= {('m', t), ('f', t)}
lines.add(('m', "I'm not going back!"))
folks = text('scripts/hideout/folks.gd'); both = lambda t: {('m', t), ('f', t)}                                       # whoever ends up in the warehouse
for t in re.findall(STR, folks[folks.index('const KINDS'):folks.index('const ALL')]):
    if t[-1:] in ('.', '!', '?') and len(t) > 2: lines |= both(t)
for t in ('Hold still!', 'Drop it! Hands!'): lines |= both(t)
for key, body in re.findall(r'\t"(\w+)": \[(.*?)\],\n', folks[folks.index('const ALL'):]):
    for t in re.findall(STR, body): lines |= {('NICK', t)} if key in ('talk', 'bluff', 'threaten', 'smash', 'food') else both(t)
for f, name_ in [('scripts/world/rooms.gd', 'const SAY'), ('scripts/hideout/regulars.gd', 'const TALK')]:
    c = text(f); c = c[c.index(name_):c.index('\n}', c.index(name_))]
    for t in re.findall(STR, c): lines |= both(t) if len(t) > 3 and ' ' in t or t.endswith(('.', '!', '?')) else set()
for f in glob.glob('scripts/hideout/*.gd') + ['scripts/world/rooms.gd', 'scripts/player/grab.gd', 'scripts/crimes/shakedown.gd']:
    c = text(f)
    for who, t in re.findall(r'Game\.say\("([A-Z\' ]+)", ' + STR, c): lines.add((who, t))
    for who, l in re.findall(r'Game\.say\("([A-Z\' ]+)", \[(.*?)\]', c): lines |= {(who, t) for t in re.findall(STR, l)}
    for t in re.findall(r'shout\([^,]+, ' + STR + r', [\d.]+\)', c): lines |= both(t)
    for l in re.findall(r'shout\([^,]+, \[(.*?)\]\.pick_random\(\), [\d.]+\)', c): lines |= {x for t in re.findall(STR, l) for x in both(t)}
# 4.0: the uniform, the roofs, the docks, the bank
def table(src, name_):                                                                                              # a constant dictionary of lists: {key: [lines]}
    at = src.index(name_); return {k: re.findall(STR, b) for k, b in re.findall(r'"(\w+)": \[(.*?)\],', src[at:src.index('\n}', at)], re.S)}
badge, tops, dock, bankw, job, prep = (text(f) for f in ('scripts/police/badge.gd', 'scripts/world/rooftops.gd', 'scripts/story/docks.gd', 'scripts/world/bank.gd', 'scripts/crimes/bank_job.gd', 'scripts/crimes/prep.gd'))
lines |= {('RADIO', t) for t in re.findall(r'"\w+": ' + STR, badge[badge.index('const RADIO'):badge.index('\n}', badge.index('const RADIO'))])}
lines |= {('OFFICER', t) for l in table(badge, 'const COP').values() for t in l} | {('NICK', t) for t in re.findall(STR, re.search(r'const MOVE := \[(.*?)\]', badge)[1])}
lines |= {x for l in table(badge, 'const WALK').values() for t in l for x in both(t)}
at = badge.index('const STOPS'); stops = badge[at:badge.index('\n}', at)]
for w, body in re.findall(r'"w": (true|false)(.*?)(?="w": |\Z)', stops, re.S):
    lines |= {('f' if w == 'true' else 'm', t) for k, t in re.findall(r'"(\w+)": ' + STR, body) if k not in ('fact', 'in', 'name', 'kind', 'look', 'car') and ' ' in t}
for k, l in table(tops, 'const LINES').items(): lines |= {('OFFICER', t) for t in l} if k == 'police' else {('DANNY', t) for t in l} if k == 'danny_low' else {x for t in l for x in both(t)}
lines |= both('Which door goes up? Try all of them.')
for l in table(dock, 'const LINES').values(): lines |= {x for t in l for x in both(t)}
lines |= {('CRANE MAN', t) for t in table(dock, 'const LINES')['knock'] + re.findall(r'return ' + STR, dock[dock.index('func refuses'):dock.index('func refuses') + 700]) if len(t) > 4}
lines |= {('DANNY', t) for t in re.findall(STR, re.search(r'const COLD := \[(.*?)\]', text('scripts/world/harbor.gd'))[1])}
for l in table(bankw, 'const SAY').values(): lines |= {x for t in l for x in both(t)}
first = lambda src, name_: [t for t in re.findall(r'\n\t*\[' + STR + r', \[', src[src.index(name_):src.index('\n\t]' if '\t' + name_ in src else '\n]', src.index(name_))])]
lines |= {('GUARD', t) for t in first(job, 'const ASK')} | {('OFFICER', re.search(r'const REAL := \[' + STR, job)[1])} | {('SERGEANT', t) for t in first(prep, 'const KNEES')} | {('CLERK', t) for t in first(prep, 'const DEAL')}
at = job.index('const DANNY'); lines |= {('DANNY', t) for t in re.findall(r'"\w+": ' + STR, job[at:job.index('\n}', at)])} | {('DANNY', t) for t in re.findall(STR, re.search(r'const FEAR := \[(.*?)\]\n', prep)[1])}
lines |= {x for t in re.findall(STR, re.search(r'const LOUD := \[(.*?)\]', job)[1]) + ['Carl? Is that you?', "Who's there? We're closed.", 'Somebody there?'] for x in both(t)}
for f in glob.glob('scripts/crimes/*.gd') + ['scripts/police/badge.gd', 'scripts/world/harbor.gd', 'scripts/world/rooftops.gd']:
    c = text(f)
    for who, t in re.findall(r'(?:\b|\.)say\("([A-Z][A-Z\' ]+)", ' + STR, c): lines.add((who, t))
    for who, l in re.findall(r'(?:\b|\.)say\("([A-Z][A-Z\' ]+)", \[(.*?)\]\.pick', c): lines |= {(who, t) for t in re.findall(STR, l)}
    for l, who in re.findall(r'shout\([^,]+, \[([^\]]*)\]\[\w+\], [\d.]+, "([A-Z][A-Z\' ]+)"', c): lines |= {(who, t) for t in re.findall(STR, l)}
for f in ('sidekick', 'helper'):                                                                                    # Danny out with the player, and at his post
    for t in re.findall(r'shout\((?:hand\.)?man, ' + STR, text(f'scripts/hideout/{f}.gd')): lines.add(('DANNY', t))
lines |= {('DANNY', t) for l in table(text('scripts/hideout/work.gd'), 'const LINES').values() for t in l}                       # and at his work
lines |= {('DANNY', t) for l in table(text('scripts/net/bosses.gd'), 'const LINES').values() for t in l}                              # 5.0: four bosses, all named Nick
# 5.1: on the roof, at the switch, and over the police radio
roof = text('scripts/hideout/roof_talk.gd'); row = lambda name_: re.findall(STR, re.search(name_ + r' := \[(.*?)\]\n', roof, re.S)[1])
before = set(lines); lines |= {('DANNY', t) for l in table(roof, 'const DANNY').values() for t in l} | {('NICK', t) for t in row('const NICK')}
lines |= {('RADIO', t) for l in table(roof, 'const ABOUT').values() for t in l} | {('RADIO', t) for t in row('const RADIO') + row('const WORD')}
lines |= {('RADIO', f'Sergeant {q} has the desk tonight. Bring him nothing.') for q in re.findall(STR, re.search(r'const SERGEANTS := \[(.*?)\]', badge)[1])}
lines |= {('RADIO', f'For everybody who forgot it again: the word tonight is {q}.')  for q in re.findall(STR, re.search(r'const CODES := \[(.*?)\]', badge)[1])}
roofs = lines - before
# 4.2: on the back of a motorcycle, the dog, and the subway
for f, name_ in [('sidekick', 'const BIKE'), ('mutt', 'const DANNY')]:
    c = text(f'scripts/hideout/{f}.gd'); at = c.index(name_); lines |= {('DANNY', t) for l in re.findall(r'"\w+": \[(.*?)\][,}]', c[at:c.index(']}', at) + 2], re.S) for t in re.findall(STR, l)}
life = text('scripts/world/under_life.gd'); lines |= {x for l in table(life, 'const SAY').values() for t in l for x in both(t)} | {('DANNY', t) for t in re.findall(r'"way": ' + STR, life)}
lines |= {x for t in re.findall(r'shout\([^,]+(?:\[-1\])?, ' + STR, text('scripts/world/under_law.gd')) for x in both(t)}
lines |= {('GUARD', t) for t in re.findall(r'\["GUARD", ' + STR, text('scripts/crimes/money_train.gd'))}
dj = text('assets/audio/radio/announcer.txt')
for l in dj.splitlines():
    if l and l[0] in '012': lines.add(('DJ' + l[0], l[2:].strip()))
lines = {(w, t.replace('\\"', '"')) for w, t in lines if '%' not in t}
name = lambda w, t: hashlib.md5(f'{w}|{t}'.encode()).hexdigest()[:12]
want = {name(w, t): (w, t) for w, t in lines}
for f in glob.glob(f'{OUT}/*.ogg') if '--list' not in sys.argv else []:
    if os.path.basename(f)[:-4] not in want: os.remove(f); os.path.exists(f + '.import') and os.remove(f + '.import')
todo = [(n, w, t) for n, (w, t) in sorted(want.items()) if not os.path.exists(f'{OUT}/{n}.ogg')]
only = [a[7:] for a in sys.argv if a.startswith('--only=')]                                              # --only=bosses: just what that script says
if only == ['roof']: todo = [q for q in todo if q[1:] in roofs]
elif only: todo = [q for q in todo if q[2] in text(f'scripts/net/{only[0]}.gd')]
print(len(want), 'lines,', len(todo), 'to speak', flush=True)
if nobody: print('no voice for', sorted(nobody))
if '--list' in sys.argv:
    import collections; print(collections.Counter(w for _, w, _ in todo).most_common()); sys.exit()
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

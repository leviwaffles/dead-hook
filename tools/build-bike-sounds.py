"""The motorcycle engines, synthesised: every firing is a short pulse rung through the pipe, laid on a closed loop. Run from the project root."""
import numpy as np, wave
SR = 32000; rng = np.random.default_rng(5)
def ring(n, modes):  # impulse response: [frequency, decay in seconds, level]
    t = np.arange(n) / SR; return sum(a * np.sin(2 * np.pi * f * t + p) * np.exp(-t / d) for f, d, a, p in modes)
def loop(rpm, fires, modes, secs=2.4, rough=.12, hiss=.05, whine=(), sharp=.0009):
    """fires: crank angles in degrees (of 720, or of 360 for a two-stroke) at which it fires, and how hard."""
    span, F = fires; cyc = span / 360. * 60. / rpm; n_c = max(4, round(secs / cyc)); N = int(round(n_c * cyc * SR)); x = np.zeros(N)
    for c in range(n_c):
        for a, g in F:
            at = (c + a / span) * cyc + rng.normal(0, rough * .004 * cyc); g_ = g * (1 + rng.normal(0, rough)); L = int(sharp * SR * 6); t = np.arange(L) / SR; p = (t / sharp) * np.exp(1 - t / sharp) * g_; i = int(at * SR); np.add.at(x, (i + np.arange(L)) % N, p); x[(i + np.arange(L)) % N] += rng.normal(0, .10, L) * p
    n = min(N, int(.35 * SR)); h = np.zeros(N); h[:n] = ring(n, modes); y = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(h), N); y /= np.abs(y).max()
    # intake and gears
    e = np.convolve(np.r_[np.abs(x), np.abs(x)], np.ones(200) / 200, 'same')[:N]; e /= max(e.max(), 1e-6); w = np.fft.rfft(rng.normal(0, 1, N)); f = np.fft.rfftfreq(N, 1 / SR); w *= np.exp(-((np.log(np.maximum(f, 1)) - np.log(1900)) / .7)**2); w = np.fft.irfft(w, N); w /= np.abs(w).max(); y = y + hiss * w * (.4 + .6 * e) * 3
    for k, a in whine: k_ = round(k * rpm / 60 * N / SR); y += a * np.sin(2 * np.pi * k_ * np.arange(N) / N) * (1 + .3 * np.sin(2 * np.pi * n_c * np.arange(N) / N))
    y = np.tanh(y / np.abs(y).max() * 1.6); y -= y.mean(); return y / np.sqrt((y**2).mean()) * .17
def save(n, y): y = np.clip(y, -.98, .98); w = wave.open(f'assets/audio/{n}.wav', 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype('<i2').tobytes()); w.close()
WASP = [(210, .012, 1., 0), (520, .008, .9, .5), (1150, .005, .8, 1.), (2300, .003, .5, .2), (3600, .002, .25, 0)]
THUMP = [(95, .030, 1., 0), (190, .018, .7, .4), (430, .009, .55, 1.), (980, .005, .30, 0), (1900, .003, .14, 0)]
TWIN = [(62, .050, 1.2, 0), (118, .034, 1., .3), (235, .016, .7, .9), (560, .008, .38, 0), (1250, .004, .18, 0)]
RACE = [(150, .014, .7, 0), (340, .010, 1., .4), (760, .006, .8, 1.), (1650, .004, .45, 0), (3100, .002, .22, 0)]
one2 = (360., [(0, 1.)]); one4 = (720., [(0, 1.)]); v = (720., [(0, 1.), (315, .88)]); four = (720., [(0, 1.), (180, .92), (360, 1.04), (540, .95)])
for name, fires, modes, at, kw in [('moped', one2, WASP, (1500, 3600, 6500), dict(hiss=.05, whine=((11, .03),))), ('single', one4, THUMP, (1250, 2800, 5600), dict(hiss=.045, whine=((9, .015),))), ('twin', v, TWIN, (850, 1700, 3200), dict(hiss=.03, rough=.16)), ('race', four, RACE, (1300, 4200, 8600), dict(hiss=.05, whine=((13, .035), (27, .015))))]:
    for q, r in zip(('idle', 'low', 'high'), at): save(f'engine_{name}_{q}', loop(r, fires, modes, **{**kw, 'rough': kw.get('rough', .12) * (1.6 if q == 'idle' else 1.)}))
print('ok')

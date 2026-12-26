"""Paint for the subway cars: eight sides of a steel car, each with its own pieces, tags, drips and dirt. Everything is drawn here, with the
typefaces the game already has. Writes assets/tex/train_c.webp (2048 x 2560, one car side per 320 rows) and assets/tex/tags_c.webp (scribbles for inside)."""
import math, random, colorsys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
W, H = 2048, 320
F = {n: f'assets/fonts/{n}.ttf' for n in ('Tilt', 'Monoton', 'Limelight', 'Oswald', 'SpecialGothic', 'BarlowCondBold')}
R = random.Random(1993); N = np.random.default_rng(93)
WORDS = ['KORE', 'ZEPH 9', 'RIOT', 'MOLE', 'ASTRO', 'DUKE 1', 'SNEEZE', 'VAPOR', 'JINX', 'OTTO', 'PLUTO', 'GHOSTY', 'BRICK', 'NOVA 3', 'RASCAL', 'WHO?']
TAGS = ['KORE', 'mole', 'zeph', 'JINX', 'duke1', 'Otto', 'nova', 'RIOT', 'who?', 'vap', '1993', 'DEE', 'sly', 'K9', 'eel']
def col(h, s=.8, v=.9): return tuple(int(c * 255) for c in colorsys.hsv_to_rgb(h % 1, s, v))
def font(n, s): return ImageFont.truetype(F[n], s)
def noise(w, h, step):
    a = N.random((h // step + 3, w // step + 3)); return np.asarray(Image.fromarray((a * 255).astype('u1')).resize((w + step, h + step), Image.BICUBIC), 'f4')[:h, :w] / 255
def warp(im, seed):
    a = np.asarray(im); h, w = a.shape[:2]; y, x = np.mgrid[0:h, 0:w].astype('f4'); r = random.Random(seed); p1, p2 = r.random() * 6, r.random() * 6
    sx = x + 9 * np.sin(y / 38 + p1) + (y - h / 2) * r.uniform(-.28, .28); sy = y + 13 * np.sin(x / 95 + p2) + 5 * np.sin(x / 31 + p1)
    sx = np.clip(sx, 0, w - 1).astype(int); sy = np.clip(sy, 0, h - 1).astype(int); return Image.fromarray(a[sy, sx])
def dil(m, r): return m.filter(ImageFilter.GaussianBlur(r * .7)).point(lambda v: 255 if v > 26 else int(v * 9))
def piece(word, w, h, hue, seed):
    r = random.Random(seed); f = font(r.choice(['Tilt', 'Tilt', 'Limelight', 'SpecialGothic']), int(h * .80)); m = Image.new('L', (w, h), 0); d = ImageDraw.Draw(m); x = 34; per = []
    for ch in word:                                                                            # letters lean on each other
        g = Image.new('L', (w, h), 0); ImageDraw.Draw(g).text((x, h * .5 + r.uniform(-14, 14)), ch, 255, font=f, anchor='lm', stroke_width=5); b = g.getbbox()
        if b is None: x += int(h * .2); continue
        g = g.rotate(r.uniform(-9, 9), center=((b[0] + b[2]) / 2, h / 2), resample=Image.BICUBIC); per.append(g); x = b[2] - int(h * .10)
        if x > w - 40: break
    per = [warp(g, seed) for g in per]
    for g in per: m = ImageChops.lighter(m, g)
    out = Image.new('RGBA', (w, h)); bg = hue + r.choice([.33, .5, .62]); cloud = Image.new('L', (w, h), 0); cd = ImageDraw.Draw(cloud); bb = m.getbbox()
    for i in range(26): cx = r.uniform(bb[0], bb[2]); cy = r.uniform(h * .22, h * .80); q = r.uniform(h * .14, h * .32); cd.ellipse([cx - q, cy - q, cx + q, cy + q], fill=255)
    out.paste(Image.new('RGBA', (w, h), col(bg, .7, .55) + (255,)), (0, 0), cloud); inner = cloud.filter(ImageFilter.GaussianBlur(14)).point(lambda v: max(0, v - 90)); out.paste(Image.new('RGBA', (w, h), col(bg + .06, .55, .85) + (255,)), (0, 0), inner)
    sh = dil(m, 7); edge = dil(m, 6)
    for k in range(16, 0, -1): out.paste(Image.new('RGBA', (w, h), col(hue + .5, .9, .22 + .02 * k) + (255,)), (k, int(k * .7)), sh)   # depth
    out.paste(Image.new('RGBA', (w, h), (10, 9, 14, 255)), (0, 0), edge); gy = np.linspace(0, 1, h)[:, None]
    for i, g in enumerate(per):
        a = np.array(col(hue + .02 * i, .85, .95), 'f4'); b = np.array(col(hue + .14 + .02 * i, .75, .90), 'f4'); c = (a * (1 - gy[..., None]) + b * gy[..., None]) * np.ones((1, w, 1)); fade = noise(w, h, 40)[..., None] * .35 + .8
        out.paste(Image.new('RGBA', (w, h), (10, 9, 14, 255)), (0, 0), dil(g, 4)); out.paste(Image.fromarray(np.clip(c * fade, 0, 255).astype('u1')).convert('RGBA'), (0, 0), g)
        hi = ImageChops.subtract(g, ImageChops.offset(g, 7, 8)).filter(ImageFilter.GaussianBlur(1.2)); out.paste(Image.new('RGBA', (w, h), (255, 255, 250, 235)), (0, 0), hi.point(lambda v: int(v * .7)))
    ring = ImageChops.subtract(dil(m, 11), dil(m, 8)); out.paste(Image.new('RGBA', (w, h), col(hue + .5, .25, 1.) + (255,)), (0, 0), ring); d = ImageDraw.Draw(out)
    for i in range(5): sx, sy, q = r.uniform(bb[0], bb[2]), r.uniform(20, h * .5), r.uniform(5, 13); d.polygon([(sx + math.cos(k * math.pi / 4) * (q if k % 2 == 0 else q * .25), sy + math.sin(k * math.pi / 4) * (q if k % 2 == 0 else q * .25)) for k in range(8)], fill=(255, 255, 255, 255))
    return out
def scrawl(d, x, y, s, c, r, w=4):                                                             # a tag: letters in one nervous line
    word = r.choice(TAGS); im = Image.new('L', (int(s * len(word) * .9) + 60, int(s * 2.2)), 0); q = ImageDraw.Draw(im); f = font(r.choice(['Tilt', 'BarlowCondBold', 'Oswald']), int(s)); q.text((24, s * .4), word, 0, font=f, stroke_width=w // 2, stroke_fill=255)
    if r.random() < .6: q.line([(16, s * 1.75), (im.width * .5, s * 1.62 + r.uniform(-6, 6)), (im.width - 20, s * 1.8)], fill=255, width=w)
    if r.random() < .3: q.arc([im.width * .3, 2, im.width * .7, s * .5], 180, 360, fill=255, width=w)
    im = warp(im, r.random()).rotate(r.uniform(-14, 14), expand=True, resample=Image.BICUBIC); d.paste(Image.new('RGBA', im.size, c), (int(x), int(y)), im)
rows = []
for n in range(8):
    base = np.stack([noise(W, H, 90) * .10 + noise(W, H, 6) * .05 + .43] * 3, -1) * np.array([.98, 1., 1.02]); y = np.arange(H)[:, None]
    for q in range(0, H, 40): base[q:q + 2] *= .62; base[q + 2:q + 4] *= 1.14                   # corrugated steel
    for q in range(0, W, 256): base[:, q:q + 2] *= .55
    if n % 2 == 0: base[228:262] = base[228:262] * np.array([.22, .36, .80])                     # the stripe they left the yard with
    im = Image.fromarray(np.clip(base * 255, 0, 255).astype('u1')).convert('RGBA'); r = random.Random(40 + n)
    for i in range(16): scrawl(im, r.uniform(0, W - 200), r.uniform(-10, H - 90), r.uniform(30, 64), r.choice([(16, 16, 20, 235), (190, 190, 196, 230), col(r.random(), .9, .55) + (235,), (20, 24, 90, 235)]), r, r.choice([4, 5, 7]))
    x = r.randint(-40, 60); hue = r.random()
    while x < W - 330:
        word = WORDS[(n * 2 + int(x / 500)) % len(WORDS)] if r.random() < .8 else r.choice(WORDS); w = min(int(len(word) * 150 + 120), 1050); h = r.randint(230, 330); p = piece(word, w, h, hue, n * 100 + x); im.alpha_composite(p, (max(0, x), max(0, H - h - r.randint(0, 24)))) if x + w <= W else im.alpha_composite(p.crop((0, 0, W - max(0, x), h)), (max(0, x), max(0, H - h)))
        x += w + r.randint(-30, 150); hue += r.uniform(.14, .4)
    for i in range(9): scrawl(im, r.uniform(0, W - 200), r.uniform(0, H - 90), r.uniform(26, 50), r.choice([(8, 8, 10, 240), (235, 235, 235, 235), (150, 12, 16, 240)]), r, 4)
    a = np.asarray(im.convert('RGB'), 'f4') / 255; d = ImageDraw.Draw(drip := Image.new('L', (W, H), 0))
    for i in range(46): dx = r.uniform(0, W); dy = r.uniform(60, 240); d.line([(dx, dy), (dx + r.uniform(-2, 2), dy + r.uniform(20, 110))], fill=r.randint(60, 150), width=r.choice([2, 3, 4]))
    k = np.asarray(drip.filter(ImageFilter.GaussianBlur(1.)), 'f4')[..., None] / 255; a = a * (1 - .55 * k)
    g = noise(W, H, 120) * .6 + noise(W, H, 24) * .4; grime = np.clip((g - .38) * 1.6, 0, 1) * .42 + np.clip((np.arange(H)[:, None] / H - .62) * 1.5, 0, 1) * .5; a = a * (1 - grime[..., None] * np.array([.80, .86, .95]))
    lum = a.mean(-1, keepdims=True); a = lum + (a - lum) * .80; rows.append((np.clip(a * .80, 0, 1) * 255).astype('u1'))
Image.fromarray(np.concatenate(rows)).save('assets/tex/train_c.webp', quality=88)
t = Image.new('RGBA', (1024, 512)); r = random.Random(7)
for i in range(46): scrawl(t, r.uniform(-20, 860), r.uniform(-10, 420), r.uniform(28, 74), r.choice([(10, 10, 14, 235), (14, 18, 84, 235), (120, 10, 16, 235), (12, 60, 34, 235), (200, 200, 205, 225)]), r, r.choice([4, 5, 7]))
t.save('assets/tex/tags_c.webp', quality=88); print('ok')

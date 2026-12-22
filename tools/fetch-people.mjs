// Microsoft Rocketbox avatars and motion capture (MIT). TGA textures are converted to WebP at 1k (2k for the player's sleeves).
import fs from 'node:fs'; import sharp from 'sharp';
const R = 'https://raw.githubusercontent.com/microsoft/Microsoft-Rocketbox/master/'; const OUT = 'assets/people';
const A = { Male_Adult_18: 'Adults', Male_Adult_04: 'Adults', Male_Adult_12: 'Adults', Male_Adult_03: 'Adults', Male_Adult_07: 'Adults', Female_Adult_09: 'Adults', Female_Adult_14: 'Adults', Wood_Male_01: 'Professions', Security_Male_01: 'Professions', Police_Male_03: 'Professions' };
const ANIM = 'm_walk_neutral_01 m_walk_fast_01 m_walk_slow_01 m_walk_cool_01 f_walk_neutral_01 m_run_neutral_01 m_run_fast_01 f_run_neutral_01 m_idle_breathe_01 m_idle_look_around_01 f_idle_breathe_01 m_idle_angry_02 m_sit_chair_breathe_01 m_crouch_idle m_cell_phone_talk_02'.split(' ');
fs.mkdirSync(OUT + '/anim', { recursive: true });
const get = async (p) => { const u = R + p.split('/').map(encodeURIComponent).join('/'); for (let i = 0; i < 6; i++) { try { const r = await fetch(u, { signal: AbortSignal.timeout(600000) }); if (r.ok) return Buffer.from(await r.arrayBuffer()); if (r.status === 404) return null; } catch { } await new Promise(r => setTimeout(r, 1000 * (i + 1))); } throw new Error('failed ' + p); };
const tree = (await (await fetch('https://api.github.com/repos/microsoft/Microsoft-Rocketbox/git/trees/master?recursive=1')).json()).tree.map(x => x.path);
function tga(b) { // uncompressed or RLE true-colour TGA -> raw RGB(A)
  const type = b[2], w = b.readUInt16LE(12), h = b.readUInt16LE(14), n = b[16] / 8, top = b[17] & 32; let p = 18 + b[0]; const o = Buffer.alloc(w * h * n);
  const put = (i, q) => { const y = (i / w) | 0, x = i % w, d = ((top ? y : h - 1 - y) * w + x) * n; o[d] = b[q + 2]; o[d + 1] = b[q + 1]; o[d + 2] = b[q]; if (n > 3) o[d + 3] = b[q + 3]; };
  if (type === 2) for (let i = 0; i < w * h; i++, p += n) put(i, p);
  else if (type === 10) for (let i = 0; i < w * h;) { const c = b[p++], k = (c & 127) + 1; for (let j = 0; j < k; j++, i++) { put(i, p); if (!(c & 128)) p += n; } if (c & 128) p += n; }
  else throw new Error('tga type ' + type); return sharp(o, { raw: { width: w, height: h, channels: n } });
}
const jobs = [];
for (const [a, g] of Object.entries(A)) {
  const d = `${OUT}/${a}`; fs.mkdirSync(d, { recursive: true });
  jobs.push(async () => { const f = `${d}/${a}.fbx`; if (!fs.existsSync(f)) fs.writeFileSync(f, await get(`Assets/Avatars/${g}/${a}/Export/${a}.fbx`)); });
  for (const p of tree.filter(x => x.startsWith(`Assets/Avatars/${g}/${a}/Textures/`) && /(color|body_normal)\.tga$/.test(x) && !/pistol/.test(x) && !/m172/.test(x))) jobs.push(async () => {
    const f = `${d}/${p.split('/').pop().replace('.tga', '.webp')}`; if (fs.existsSync(f)) return; const im = tga(await get(p)); await im.resize(a === 'Male_Adult_18' ? 2048 : 1024, null, { withoutEnlargement: true }).webp({ quality: 88 }).toFile(f); console.log(f);
  });
}
for (const n of ANIM) jobs.push(async () => { const f = `${OUT}/anim/${n}.fbx`; if (fs.existsSync(f)) return; const p = tree.find(x => x === `Assets/Animations/all_animations_max_motextr_xy/${n}.max.fbx`) ?? tree.find(x => x.endsWith(`/${n}.max.fbx`)); fs.writeFileSync(f, await get(p)); console.log(f, p); });
await Promise.all(Array.from({ length: 4 }, async () => { while (jobs.length) try { await jobs.shift()(); } catch (e) { console.log('ERR', e.message); } })); console.log('done');

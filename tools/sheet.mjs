// Contact sheet: node tools/sheet.mjs out.jpg <cell width> <columns> files...
import sharp from 'sharp';
const [out, W, C, ...f] = process.argv.slice(2); const w = +W, c = +C, h = Math.round(w * 9 / 16); const comps = [];
for (let i = 0; i < f.length; i++) comps.push({ input: await sharp(f[i]).resize(w, h, { fit: 'contain', background: '#444' }).flatten({ background: '#444' }).png().toBuffer(), left: i % c * w, top: (i / c | 0) * h });
await sharp({ create: { width: w * c, height: Math.ceil(f.length / c) * h, channels: 3, background: '#222' } }).composite(comps).jpeg({ quality: 88 }).toFile(out);

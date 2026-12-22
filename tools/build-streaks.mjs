// Turns ambientCG leak masks into dark RGBA streak decals.
import sharp from 'sharp';
for (const [i, id] of [[0, 'Leaking012A'], [1, 'Leaking017B'], [2, 'Leaking019A'], [3, 'Leaking016A']]) {
  const { data, info } = await sharp(`.cache/acg/x_${id}/${id}_1K-PNG_Color.png`).greyscale().blur(1.2).raw().toBuffer({ resolveWithObject: true });
  const n = info.width * info.height, o = Buffer.alloc(n * 4);
  for (let p = 0; p < n; p++) { const x = p % info.width / info.width, y = (p / info.width | 0) / info.height; const v = Math.min(1, (255 - data[p * info.channels]) / 60); const e = Math.min(1, Math.min(x, 1 - x) * 8) * Math.min(1, Math.min(y, 1 - y) * 6); o[p * 4] = 22; o[p * 4 + 1] = 18; o[p * 4 + 2] = 14; o[p * 4 + 3] = v * e * 235; }
  await sharp(o, { raw: { width: info.width, height: info.height, channels: 4 } }).webp({ quality: 85 }).toFile(`assets/decals/leak_${i}.webp`);
}

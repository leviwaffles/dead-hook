// Packs ambientCG decal sets into RGBA WebP (colour + opacity) and matching normal maps for Godot Decal nodes.
import sharp from 'sharp'; import fs from 'node:fs';
const S = '.cache/acg/x_', O = 'assets/decals/';
const pack = async (id, name, size = 1024) => {
  const b = `${S}${id}/${id}_1K-PNG`; const op = `${b}_Opacity.png`;
  const col = sharp(`${b}_Color.png`).resize(size, null);
  const meta = await sharp(`${b}_Color.png`).metadata();
  if (fs.existsSync(op)) { const { data, info } = await col.removeAlpha().raw().toBuffer({ resolveWithObject: true }); const a = await sharp(op).resize(info.width, info.height, { fit: 'fill' }).greyscale().raw().toBuffer({ resolveWithObject: true }); const o = Buffer.alloc(info.width * info.height * 4); for (let i = 0; i < info.width * info.height; i++) { o[i * 4] = data[i * 3]; o[i * 4 + 1] = data[i * 3 + 1]; o[i * 4 + 2] = data[i * 3 + 2]; o[i * 4 + 3] = a.data[i * a.info.channels]; } await sharp(o, { raw: { width: info.width, height: info.height, channels: 4 } }).webp({ quality: 88 }).toFile(`${O}${name}.webp`); }
  else await col.webp({ quality: 88 }).toFile(`${O}${name}.webp`);
  if (/Manhole/.test(id)) await sharp(`${b}_NormalGL.png`).webp({ quality: 90 }).toFile(`${O}${name}_n.webp`);
  const st = await sharp(`${O}${name}.webp`).stats(); console.log(id, name, 'channels', meta.channels, 'alpha mean', st.channels[3]?.mean.toFixed(0));
};
await Promise.all([['Leaking012A', 'leak_0'], ['Leaking013A', 'leak_1'], ['Leaking014A', 'leak_2'], ['Leaking016A', 'leak_3'], ['Leaking017B', 'leak_4'], ['Leaking019A', 'leak_5'], ['Leaking008', 'leak_6'], ['GraffitiSet001', 'graffiti'], ['ManholeCover009', 'manhole_0'], ['ManholeCover004', 'manhole_1']].map(a => pack(...a)));
await sharp(`${S}Scratches004/Scratches004_1K-PNG_Opacity.png`).greyscale().webp({ quality: 85 }).toFile('assets/tex/scratches.webp'); await sharp(`${S}SurfaceImperfections013/SurfaceImperfections013_1K-PNG_Opacity.png`).greyscale().webp({ quality: 85 }).toFile('assets/tex/smudge.webp');

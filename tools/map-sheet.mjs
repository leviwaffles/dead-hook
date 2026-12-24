// Lays the 16 aerial photos (tools/map-photos.sh) out 4 by 4 for scripts/ui/city_map.gd.
import sharp from 'sharp'; import fs from 'fs';
const W = 1024, H = 620, parts = [];
for (let n = 0; n < 16; n++) { const f = `.cache/map/m_${String(n).padStart(2, '0')}.png`; if (!fs.existsSync(f)) throw new Error('missing ' + f);
  parts.push({ input: await sharp(f).resize(W, H, { fit: 'fill', kernel: 'lanczos3' }).removeAlpha().png().toBuffer(), left: (n % 4) * W, top: Math.floor(n / 4) * H }); }
await sharp({ create: { width: W * 4, height: H * 4, channels: 3, background: '#000' } }).composite(parts).webp({ quality: 88 }).toFile('assets/tex/citymap_c.webp');
console.log('assets/tex/citymap_c.webp', fs.statSync('assets/tex/citymap_c.webp').size >> 10, 'KB');
if (fs.existsSync('.cache/map/m_pier.png')) await sharp('.cache/map/m_pier.png').resize(1024, 620, { fit: 'fill', kernel: 'lanczos3' }).removeAlpha().webp({ quality: 88 }).toFile('assets/tex/citymap_pier_c.webp');

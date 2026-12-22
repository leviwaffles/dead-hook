// Downloads CC0 textures and models from Poly Haven into public/assets.
// Textures are recompressed: <id>_c.webp (colour), _n.webp (GL normal), _r.webp (AO/rough/metal).
import fs from 'node:fs'; import path from 'node:path'; import sharp from 'sharp';
const OUT = 'assets';
export const TEX = {
  asphalt: 'asphalt_02', asphaltWorn: 'worn_asphalt', sidewalk: 'concrete_pavement_02', concrete: 'concrete_wall_006', concreteDirty: 'dirty_concrete',
  brickRed: 'red_brick', brickDark: 'dark_brick_wall', brickBrown: 'brown_brick_02', brickYellow: 'yellow_brick', brickPainted: 'painted_brick', brickFactory: 'factory_brick',
  stone: 'granite_tile', plaster: 'damaged_plaster', rust: 'rusty_metal_02', paintedMetal: 'rusty_painted_metal', metal: 'metal_plate', shutter: 'painted_metal_shutter',
  shutterRust: 'rusty_metal_shutter', corrugated: 'worn_corrugated_iron', tiles: 'long_white_tiles', wood: 'wood_planks_grey', roof: 'tarred_gravel', leather: 'fabric_leather_02',
  denim: 'denim_fabric', grate: 'metal_grate_rusty', greenMetal: 'green_metal_rust', fabric: 'fabric_pattern_07', interior: 'worn_plaster_wall',
};
const MODELS = 'modular_fire_escape trashbag fire_hydrant metal_trash_can covered_car street_lamp_02 korean_public_payphone_01 water_manhole_cover security_light exterior_aircon_unit rollershutter_door modular_chainlink_fence concrete_road_barrier cardboard_box_01 wooden_crate_01 plastic_crate_01 old_tyre utility_box_01 utility_box_02 power_box_01 modular_electric_cables hand_truck modular_metal_gutter industrial_wall_sconce crowbar_01 street_rat boombox cigarette_pack'.split(' ');
const get = async (u) => { for (let i = 0; i < 4; i++) { try { const r = await fetch(u); if (r.ok) return Buffer.from(await r.arrayBuffer()); if (r.status === 404) return null; } catch { /* retry */ } await new Promise(r => setTimeout(r, 800 * (i + 1))); } throw new Error('failed ' + u); };
const files = async (id) => JSON.parse((await get(`https://api.polyhaven.com/files/${id}`)).toString());
async function tex(name, id) {
  if (fs.existsSync(`${OUT}/tex/${name}_r.webp`)) return;
  const f = await files(id); const res = name.startsWith('brick') || name === 'sidewalk' || name.startsWith('asphalt') ? '2k' : '1k';
  const pick = (k) => f[k]?.[res]?.jpg?.url;
  const c = pick('Diffuse') ?? pick('diff') ?? pick('col_01') ?? pick('coll1') ?? pick('col_1') ?? Object.entries(f).find(([k]) => /diff|col/i.test(k))?.[1]?.[res]?.jpg?.url;
  const n = pick('nor_gl'), arm = pick('arm');
  if (!c || !n) { console.log('MISSING', name, id, Object.keys(f).join()); return; }
  const [cb, nb] = await Promise.all([get(c), get(n)]);
  await sharp(cb).webp({ quality: 86 }).toFile(`${OUT}/tex/${name}_c.webp`);
  await sharp(nb).webp({ quality: 90, smartSubsample: true }).toFile(`${OUT}/tex/${name}_n.webp`);
  let ab; if (arm) ab = await get(arm); else { const rough = pick('Rough'); const g = await sharp(await get(rough)).greyscale().toColourspace('b-w').raw().toBuffer({ resolveWithObject: true }); const { width, height } = g.info; const o = Buffer.alloc(width * height * 3); for (let i = 0; i < width * height; i++) { o[i * 3] = 255; o[i * 3 + 1] = g.data[i * g.info.channels]; } ab = await sharp(o, { raw: { width, height, channels: 3 } }).png().toBuffer(); }
  await sharp(ab).webp({ quality: 86 }).toFile(`${OUT}/tex/${name}_r.webp`); console.log('tex', name, id);
}
async function model(id) {
  const d = `${OUT}/models/${id}`; if (fs.existsSync(`${d}/${id}.gltf`)) return;
  const g = (await files(id)).gltf['1k'].gltf; let doc = JSON.parse((await get(g.url)).toString());
  await Promise.all(Object.entries(g.include).map(async ([rel, f]) => { const b = await get(f.url); const p = path.join(d, rel); fs.mkdirSync(path.dirname(p), { recursive: true }); if (/\.(jpg|png)$/.test(rel)) await sharp(b).webp({ quality: 86 }).toFile(p.replace(/\.(jpg|png)$/, '.webp')); else fs.writeFileSync(p, b); }));
  for (const im of doc.images ?? []) { im.uri = im.uri.replace(/\.(jpg|png)$/, '.webp'); im.mimeType = 'image/webp'; }
  fs.writeFileSync(`${d}/${id}.gltf`, JSON.stringify(doc)); console.log('model', id);
}
const jobs = [...Object.entries(TEX).map(([n, i]) => () => tex(n, i)), ...MODELS.map(m => () => model(m))];
await Promise.all(Array.from({ length: 10 }, async () => { while (jobs.length) { const j = jobs.shift(); try { await j(); } catch (e) { console.log('ERR', e.message); } } }));

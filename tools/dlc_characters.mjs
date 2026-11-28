// DLC character packs (Julius, Maria, Richter, Yoko, Simon, Getsu Fuma): inventory, base record, text, sprites, anim maps (docs/DLC_CHARACTERS.md).
// Usage: node tools/dlc_characters.mjs <extracted dlc root (NN/ per package)> <repo root> [--no-sprites]
//   - lists every extracted file per character package            -> assets/json/dlc_characters.json (files)
//   - decodes data/player/player_<name>.def (one-record player_default.def layout, DATA_TABLES.md 4) and the package text (names, bio)
//   - bakes data/opd/player/* into godot/assets/players (+ index.json) and data/opd/weapon/* into godot/assets/fx/weapon (+ index.json)
//   - converts data/menu/*.dds (chara_SELnn, ui_charann, ui_facenn, g_facenn; nn = character id - 1) to godot/assets/ui/menu/*.png
//   - finds each player DLL's 268-entry anim id table and adds it to godot/assets/players/animmap.json under the character name
import fs from 'node:fs'; import path from 'node:path'; import { spawnSync } from 'node:child_process'; import { fileURLToPath } from 'node:url';
import { xexImage } from './xex_extract.mjs';

const [root, repo, ...rest] = process.argv.slice(2);
if (!root || !repo) { console.error('usage: node tools/dlc_characters.mjs <dlc root> <repo root> [--no-sprites]'); process.exit(1); }
const TOOLS = path.dirname(fileURLToPath(import.meta.url));
const NO_SPRITES = rest.includes('--no-sprites');
const P = (...a) => path.join(repo, ...a);
const sh = (script, ...a) => { const r = spawnSync(process.execPath, [path.join(TOOLS, script), ...a], { encoding: 'utf8' }); if (r.status !== 0) throw new Error(script + ': ' + (r.stderr || r.stdout)); return r.stdout; };
const walk = (d, out = []) => { for (const e of fs.readdirSync(d, { withFileTypes: true })) { const p = path.join(d, e.name); e.isDirectory() ? walk(p, out) : out.push(p); } return out; };

// kinds of the global item id (DATA_TABLES.md 4): thresholds at exe 0x821d487c
const TH = [1, 41, 51, 551, 1551, 1651, 1851, 1861, 2061, 2161, 2211, 2221, 2321, 7321, 8321, 8331];
const KIND = { 3: ['weaponset', 'weapon'], 4: ['guardset', 'guard'], 5: ['subweaponset', 'subweapon'], 6: ['soulset', 'soul'], 7: ['darkmagicset', 'dark magic'], 8: ['learningset', 'learning'], 9: ['glyphset', 'glyph'],
  10: ['spiritset', 'spirit (INFERRED)'], 11: ['beast4set', 'beast (INFERRED)'], 12: ['martialartsset', 'martial art'], 13: ['useset', 'use item'], 14: ['specialset', 'special'], 15: ['personalskillset', 'personal skill'] };
const J = (p) => JSON.parse(fs.readFileSync(p, 'utf8'));
const tables = {};
function rows(t) {
  if (tables[t]) return tables[t];
  const base = fs.existsSync(P('assets/json', t + '_named.json')) ? J(P('assets/json', t + '_named.json')) : fs.existsSync(P('assets/json', t + '.json')) ? J(P('assets/json', t + '.json')) : [];
  const arr = (base.records || base).slice();
  const dp = P('assets/json', t + '_dlc_named.json');
  if (fs.existsSync(dp)) for (const r of J(dp).records) arr[r.local] = r;
  return (tables[t] = arr);
}
function itemName(id) {
  if (!id) return null;
  let k = 0; while (k < TH.length && id >= TH[k]) k++;
  const local = id - TH[k - 1], kd = KIND[k];
  if (!kd) return { id, kind: k, local, table: null, name: null };
  const r = rows(kd[0])[local];
  return { id, kind: k, kindName: kd[1], local, name: r ? (r.name ?? null) : null };
}

const str = (b, o, n) => { let e = o; while (e < o + n && b[e]) e++; return b.toString('latin1', o, e); };
function decodeDef(b) {
  const count = b.readUInt32BE(0); if (count !== 1) throw new Error('def count ' + count);
  const o = 4, u32 = (x) => b.readUInt32BE(o + x), u16 = (x) => b.readUInt16BE(o + x), n = b[o + 0x89];
  const equip = []; for (let i = 0; i < 15; i++) equip.push(u32(0x2c + 4 * i));
  return {
    charId: u32(0), textRefs: [u32(4), u32(8), u32(0xc)], f10: b.readInt32BE(o + 0x10), f14: [u16(0x14), u16(0x16), u16(0x18), u16(0x1a)],
    hp: u16(0x1c), mp: u16(0x1e), stats: { STR: b[o + 0x22], INT: b[o + 0x23], CON: b[o + 0x24], MND: b[o + 0x25], LCK: b[o + 0x26] }, slotMask: '0x' + u16(0x28).toString(16),
    equip: equip.map((id, slot) => ({ slot, ...(itemName(id) || { id: 0 }) })).filter((e) => e.id), name: str(b, o + 0x68, 16), model: str(b, o + 0x78, 16),
    kind: b[o + 0x88], skillIds: Array.from({ length: n }, (_, i) => u32(0x8c + 4 * i)).map(itemName), size: b.length,
  };
}

// 268-entry anim id table {u32 opd anim (255 none), u32 mode <= 3}: starts {0,0},{255,0},{x,2} (Jonathan's head; Fuma's third entry is {1,2}), must be unique in the image
function findAnimTable(dll, animCount) {
  const { img, loadAddr } = xexImage(fs.readFileSync(dll)); const hits = [];
  for (let o = 0; o + 268 * 8 <= img.length; o += 4) {
    if (img.readUInt32BE(o) !== 0 || img.readUInt32BE(o + 4) !== 0 || img.readUInt32BE(o + 8) !== 255 || img.readUInt32BE(o + 12) !== 0 || img.readUInt32BE(o + 20) !== 2) continue;
    let ok = true; for (let i = 0; i < 268 && ok; i++) { const a = img.readUInt32BE(o + i * 8), m = img.readUInt32BE(o + i * 8 + 4); ok = (a < animCount || a === 255) && m <= 3; }
    if (ok) hits.push(o);
  }
  if (hits.length !== 1) return { hits: hits.map((h) => '0x' + (h + loadAddr).toString(16)) };
  const o = hits[0], map = []; for (let i = 0; i < 268; i++) { const a = img.readUInt32BE(o + i * 8); map.push(a === 255 ? null : [a, img.readUInt32BE(o + i * 8 + 4)]); }
  return { table: '0x' + (o + loadAddr).toString(16), map };
}

function bakeInto(src, outDir, indexPath, flat, tag) {   // bake an opd subtree to a scratch dir, copy the assets in and merge them into index.json
  const tmp = P('_scratch/rebuild/dlcchar_bake', tag); fs.rmSync(tmp, { recursive: true, force: true });
  sh('bake_opd_tree.mjs', src, tmp, ...(flat ? ['--flat'] : []));
  const bi = J(path.join(tmp, 'index.json'));
  const idx = fs.existsSync(indexPath) ? J(indexPath) : { assets: [], issues: [] };
  for (const a of bi.assets) {
    fs.rmSync(path.join(path.dirname(indexPath), ...a.path.split('/')), { recursive: true, force: true });
    fs.cpSync(path.join(tmp, ...a.path.split('/')), path.join(path.dirname(indexPath), ...a.path.split('/')), { recursive: true });
    idx.assets = idx.assets.filter((x) => x.path !== a.path || x.folder !== a.folder); idx.assets.push(a);
  }
  for (const i of bi.issues) idx.issues.push(i);
  fs.writeFileSync(indexPath, JSON.stringify(idx));
  return bi.assets;
}

const out = { characters: [] };
const dirs = fs.readdirSync(root).filter((d) => /^\d+$/.test(d)).sort();
const animPath = P('godot/assets/players/animmap.json');
const animmap = fs.existsSync(animPath) ? J(animPath) : {};
for (const d of dirs) {
  const base = path.join(root, d), defs = fs.existsSync(path.join(base, 'data/player')) ? fs.readdirSync(path.join(base, 'data/player')).filter((f) => /^player_.*\.def$/.test(f)) : [];
  if (!defs.length) continue;
  const pkg = Number(fs.readdirSync(path.join(base, '000info'))[0].match(/\d+/)[0]);
  const def = decodeDef(fs.readFileSync(path.join(base, 'data/player', defs[0])));
  const tdir = P('_scratch/rebuild/dlcchar_text', d); sh('decode_text.mjs', path.join(base, 'data'), tdir);
  const txt = J(path.join(tdir, 'text_en.json')).strings;
  const files = walk(base).map((f) => ({ path: path.relative(base, f).split(path.sep).join('/'), size: fs.statSync(f).size })).sort((a, b) => a.path.localeCompare(b.path));
  const c = { package: pkg, dir: d, def: defs[0], defData: def, textEn: txt.filter((s) => s !== ''), files, sprites: [], weaponSprites: [], animmap: null };
  const dll = fs.readdirSync(path.join(base, 'data/player')).find((f) => /^dll.*\.dll$/i.test(f));
  if (!NO_SPRITES && fs.existsSync(path.join(base, 'data/opd/player'))) {
    c.sprites = bakeInto(path.join(base, 'data/opd/player'), P('godot/assets/players'), P('godot/assets/players/index.json'), true, d + '_player');
    if (fs.existsSync(path.join(base, 'data/opd/weapon'))) c.weaponSprites = bakeInto(path.join(base, 'data/opd/weapon'), P('godot/assets/fx/weapon'), P('godot/assets/fx/weapon/index.json'), false, d + '_weapon');
  }
  if (!NO_SPRITES && fs.existsSync(path.join(base, 'data/menu'))) {   // select / book / HUD portraits, same names as the base ones (id - 1)
    fs.mkdirSync(P('godot/assets/ui/menu'), { recursive: true });
    for (const f of fs.readdirSync(path.join(base, 'data/menu')).filter((f) => /.dds$/i.test(f))) sh('dds2png.mjs', path.join(base, 'data/menu', f), P('godot/assets/ui/menu', f.replace(/.dds$/i, '.png')));
  }
  if (dll && c.sprites.length) {
    const t = findAnimTable(path.join(base, 'data/player', dll), c.sprites[0].anims);
    c.animmap = t.table ? { dll, table: t.table, sprite: 'players/' + c.sprites[0].path, used: t.map.filter(Boolean).length } : { dll, hits: t.hits };
    if (t.table) animmap[def.name] = { dll, table: t.table, sprite: 'players/' + c.sprites[0].path, map: t.map };
  }
  out.characters.push(c);
  console.log(`dlc_characters: ${def.name} (package ${pkg}): ${files.length} files, sprites ${c.sprites.map((s) => s.id + ' ' + s.anims + ' anims').join(', ')}, animmap ${c.animmap ? (c.animmap.table || 'NOT FOUND ' + JSON.stringify(c.animmap.hits)) : '-'}`);
}
if (!NO_SPRITES) { fs.mkdirSync(path.dirname(animPath), { recursive: true }); fs.writeFileSync(animPath, JSON.stringify(animmap)); }
fs.mkdirSync(P('assets/json'), { recursive: true });
fs.writeFileSync(P('assets/json/dlc_characters.json'), JSON.stringify(out, null, 1) + '\n');

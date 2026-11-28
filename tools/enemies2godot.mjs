// Bake every enemy/boss OPD (indexed + palette, tools/opd2godot.mjs) to godot/assets/enemies/<asset>/ and join EnemyParam stats.
//   node tools/enemies2godot.mjs <extracted data dir> <EnemyParam_named.json> <out dir>   (rebuild_assets.mjs step 4b)
// asset id = lowercase OPD name without "p_"; boss/ assets get the prefix "boss_". Stats row = EnemyParam record whose name equals the folder or OPD name
// (case-insensitive, trailing digits and "_" ignored). Writes <out>/index.json (list + unmatched/failed report; docs/ENEMIES.md).
import fs from 'fs'; import path from 'path'; import { spawnSync } from 'child_process';
import { fileURLToPath } from 'url';
const [,, dataDir, paramJson, outDir] = process.argv;
const tool = path.join(path.dirname(fileURLToPath(import.meta.url)), 'opd2godot.mjs');
const LAYER_SPLIT = new Set(['boss_asyu']);   // opd2godot --layer-split: the cape's layer 0 / 1 images (Astarte, docs/enemies/asyu.md Stage C1)
const PART_PNGS = { boss_asyu: '2',  succ: '20', honeb: '21', frank: '95', disk00: Array.from({ length: 23 }, (_, i) => i).join(',') };   // frames whose parts are baked one by one (opd2godot --part-pngs): Yorick's death frame 20; Bone Pillar's death frame 21 (7 shards); The Creature's fallen-body frame 95 (14 pieces); Disc Armor's body frames 0..22 (its death drops every part of the shown frame)
const norm = s => s.toLowerCase().replace(/\.opd$/, '').replace(/^p_/, '').replace(/_/g, '').replace(/\d+$/, '');
const rows = JSON.parse(fs.readFileSync(paramJson, 'utf8')).records, byName = new Map();
const exact = new Map(rows.map(r => [r.name.toLowerCase().replace(/_/g, ''), r]));
for (const r of rows) { const k = norm(r.name); if (!byName.has(k)) byName.set(k, r); }
const find = (folder, f) => { const s = x => x.toLowerCase().replace(/\.opd$/, '').replace(/^p_/, '').replace(/_/g, ''); return exact.get(s(f)) || exact.get(s(folder)) || byName.get(norm(folder)) || byName.get(norm(f)) || null; };
const hp = r => (((r.o04 & 0xffff) << 16) | (r.o06 & 0xffff)) >>> 0;
const index = [], noRow = [], failed = [], used = new Set();
for (const kind of ['enemy', 'boss']) {
  const base = path.join(dataDir, 'opd', kind); if (!fs.existsSync(base)) continue;
  for (const folder of fs.readdirSync(base).sort()) {
    const opds = fs.readdirSync(path.join(base, folder)).filter(f => /\.opd$/i.test(f)).sort();
    for (const f of opds) {
      const id = (kind === 'boss' ? 'boss_' : '') + f.toLowerCase().replace(/\.opd$/, '').replace(/^p_/, '');
      const dst = path.join(outDir, id), r = spawnSync(process.execPath, [tool, path.join(base, folder, f), dst, ...(PART_PNGS[id] ? ['--part-pngs', PART_PNGS[id]] : []), ...(LAYER_SPLIT.has(id) ? ['--layer-split'] : [])], { encoding: 'utf8' });
      if (r.status !== 0) { failed.push({ id, reason: (r.stderr || r.stdout).trim().split('\n').pop() }); continue; }
      const obj = JSON.parse(fs.readFileSync(path.join(dst, 'object.json'), 'utf8'));
      const row = find(folder, f); if (row) used.add(row.name);
      const e = { id, kind, folder, opd: f, frames: obj.frames.length, anims: obj.anims.length, palette: obj.paletteName,
        stats: row ? { name: row.name, display_name: row.display_name || null, hp: hp(row), name_confidence: row.name_confidence || null, record: row } : null };
      if (!row) noRow.push(id); if (!obj.anims.length) failed.push({ id, reason: 'no anims (skeleton/joint animated)' });
      fs.writeFileSync(path.join(dst, 'enemy.json'), JSON.stringify(e)); index.push({ ...e, stats: row ? { name: row.name, display_name: e.stats.display_name, hp: e.stats.hp } : null });
    }
  }
}
const unusedRows = rows.map(r => r.name).filter(n => !used.has(n));
fs.mkdirSync(outDir, { recursive: true });
fs.writeFileSync(path.join(outDir, 'index.json'), JSON.stringify({ assets: index, noEnemyParamRow: noRow, issues: failed, enemyParamRowsWithoutAsset: unusedRows }));
console.log(`${index.length} assets; no EnemyParam row: ${noRow.join(', ') || '-'}; issues: ${failed.map(x => x.id + ' (' + x.reason + ')').join('; ') || '-'}; rows without asset: ${unusedRows.join(', ') || '-'}`);

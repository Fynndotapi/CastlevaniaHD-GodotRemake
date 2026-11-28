// .jnt2 joint-skeleton animation -> JSON (format: docs/JNT2.md, player code in default.xex 0x823cecc0..0x823d2648).
// Usage: node tools/jnt2.mjs file.jnt2 [out.json]        (no out: print a summary)
//        node tools/jnt2.mjs --dir <data> <enemiesDir>   (all jnt2 under data/opd -> <enemiesDir>/<id>/skeleton.json,
//                                                         id found via the opd name in <enemiesDir>/<id>/object.json)
import fs from 'fs';
import path from 'path';

export function parseJnt2(buf) {
  const b = buf;
  if (b[0] !== 0x01 || b[1] !== 0x23) throw new Error('not a jnt2 (magic 01 23)');
  const nameLen = b[2];
  const opd = b.subarray(3, 3 + nameLen).toString('latin1');
  const h = {
    unk20: b.readUInt16BE(0x20),
    rootX: b.readInt16BE(0x22), rootY: b.readInt16BE(0x24), // root joint position (CONFIRMED 0x823d0034)
    nJoints: b[0x26], unk27: b[0x27], nDraw: b[0x28], nPoints8: b[0x29], nPoses: b[0x2a], nPoints4: b[0x2b], nAnims: b[0x2c],
  };
  let o = 0x30;
  const joints = [];
  for (let i = 0; i < h.nJoints; i++, o += 4) {
    const f = b[o + 2];
    joints.push({ parent: b[o] === 0xff ? -1 : b[o], frame: b[o + 1] === 0xff ? -1 : b[o + 1],
      flags: f, quarter: f & 3, inheritAngle: !!(f & 4), flipX: !!(f & 8), flipY: !!(f & 0x10), prio: b[o + 3] });
  }
  const poses = [];
  for (let p = 0; p < h.nPoses; p++) {
    const pose = { anchor: b[o] === 0xff ? -1 : b[o], anchorY: b[o + 1], joints: [] };
    o += 2;
    for (let i = 0; i < h.nJoints; i++, o += 4)
      pose.joints.push({ angle: b.readInt16BE(o), len: b.readInt8(o + 2), frame: b[o + 3] === 0xff ? -1 : b[o + 3] });
    poses.push(pose);
  }
  const points8 = [];
  for (let i = 0; i < h.nPoints8; i++, o += 8) points8.push([...b.subarray(o, o + 8)]);
  const points4 = [];
  for (let i = 0; i < h.nPoints4; i++, o += 4) points4.push([...b.subarray(o, o + 4)]);
  const draw = [...b.subarray(o, o + h.nDraw)]; o += h.nDraw;
  const anims = [];
  for (let a = 0; a < h.nAnims; a++) {
    const n = b[o++]; const steps = [];
    for (let s = 0; s < n; s++, o += 3) steps.push({ pose: b[o], dur: b[o + 1], ease: b[o + 2] & 3, flags: b[o + 2] });
    anims.push({ steps });
  }
  if (o !== b.length) throw new Error(`parse ended at ${o}, file is ${b.length}`);
  return { opd, header: h, joints, poses, points8, points4, draw, anims };
}

function walk(d) { return fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)]); }

const args = process.argv.slice(2);
if (args[0] === '--dir') {
  const [data, enemies] = args.slice(1);
  const byOpd = new Map();
  for (const id of fs.readdirSync(enemies)) {
    const oj = path.join(enemies, id, 'object.json');
    if (fs.existsSync(oj)) byOpd.set(JSON.parse(fs.readFileSync(oj, 'utf8')).source.toLowerCase() + '|' + id, id);
  }
  let n = 0;
  for (const f of walk(path.join(data, 'opd')).filter((f) => f.toLowerCase().endsWith('.jnt2'))) {
    const j = parseJnt2(fs.readFileSync(f));
    // same opd name can exist in two folders (enemy/last, boss/last): prefer the id whose object.json sits beside a same-named source folder
    const folder = path.basename(path.dirname(f)).toLowerCase();
    const cands = [...byOpd.entries()].filter(([k]) => k.startsWith(j.opd.toLowerCase() + '|')).map(([, id]) => id);
    const id = cands.find((c) => c.toLowerCase().includes(folder) && path.dirname(f).includes('boss') === c.startsWith('boss_')) || cands[0];
    if (!id) { console.log(`skip ${f}: no baked object for ${j.opd}`); continue; }
    j.source = path.relative(data, f).split(path.sep).join('/');
    fs.writeFileSync(path.join(enemies, id, 'skeleton.json'), JSON.stringify(j) + '\n'); n++;
  }
  console.log(`jnt2: ${n} skeletons written`);
} else if (args[0]) {
  const j = parseJnt2(fs.readFileSync(args[0]));
  if (args[1]) fs.writeFileSync(args[1], JSON.stringify(j, null, 1) + '\n');
  else console.log(`${j.opd}: ${j.header.nJoints} joints, ${j.poses.length} poses, ${j.anims.length} anims (${j.anims.map((a) => a.steps.length).join(' ')}), draw ${j.draw.length}, points8 ${j.points8.length}, points4 ${j.points4.length}, root (${j.header.rootX},${j.header.rootY})`);
} else console.log('usage: node tools/jnt2.mjs file.jnt2 [out.json] | --dir <data> <enemiesDir>');

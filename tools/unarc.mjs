// HoD .arc unpacker. Usage: node unarc.mjs file.arc outdir   (or: node unarc.mjs dir outdir -> all arcs)
// Format (BE): u32 magic 0x19751120, u32 ver=1, u32 count, u32 0; count x {u32 nameOff,u32 dataOff,u32 rawSize,u32 packedSize}; names NUL-terminated; data zlib if packed!=raw else stored.
import fs from 'fs'; import path from 'path'; import zlib from 'zlib';
function unarc(f, out) {
  const b = fs.readFileSync(f);
  if (b.readUInt32BE(0) !== 0x19751120) throw new Error('bad magic ' + f);
  const n = b.readUInt32BE(8); let total = 0;
  for (let i = 0; i < n; i++) {
    const [no, d, raw, pk] = [0, 4, 8, 12].map(k => b.readUInt32BE(0x10 + i * 16 + k));
    const name = b.toString('ascii', no, b.indexOf(0, no));
    const data = b.subarray(d, d + pk);
    const r = pk === raw ? data : zlib.inflateSync(data);
    if (r.length !== raw) console.warn('size mismatch', name, r.length, raw);
    const dst = path.join(out, name); fs.mkdirSync(path.dirname(dst), { recursive: true }); fs.writeFileSync(dst, r); total++;
  }
  return total;
}
const [src, out] = process.argv.slice(2);
const files = fs.statSync(src).isDirectory() ? fs.readdirSync(src).filter(x => x.endsWith('.arc')).map(x => path.join(src, x)) : [src];
let t = 0; for (const f of files) t += unarc(f, out); console.log(files.length, 'arcs,', t, 'files');

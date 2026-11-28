// Convert a stage .hit2 (room/collision grid) to a compact Godot-friendly .bin.
//   node tools/hit2bin.mjs <stageNN_MM_hit.hit2> <out.bin>
// hit2: "*HT*", u16 W, u16 H, u32 gridOffset(=0x120), u32 nRooms; then W*H big-endian u16 cells (row-major, 16px tiles).
// cell = (roomId << 8) | collisionType. See docs/STAGES.md.
// bin: u16le W, u16le H, then W*H*2 bytes (roomId, collisionType) per cell.
// Also writes <out without _hit.bin>_rooms.json: the per-room .hit2 neighbour lists {room: [rooms]} (header table from 0x10: count byte + room ids per room 1..n; the box search
// 0x823c4e00 tests a region only in the query's own room, these listed rooms and room 0; docs/STAGES.md).
import fs from 'fs';
const [,, src, dst] = process.argv, d = fs.readFileSync(src);
if (d.toString('latin1', 0, 4) !== '*HT*') throw new Error('not hit2');
const W = d.readUInt16BE(4), H = d.readUInt16BE(6), off = d.readUInt32BE(8);
const out = Buffer.alloc(4 + W * H * 2); out.writeUInt16LE(W, 0); out.writeUInt16LE(H, 2);
for (let i = 0; i < W * H; i++) { const v = d.readUInt16BE(off + i * 2); out[4 + i * 2] = v >> 8; out[5 + i * 2] = v & 255; }
fs.mkdirSync(dst.replace(/[^\\/]+$/, '') || '.', { recursive: true }); fs.writeFileSync(dst, out); console.log(`${W}x${H} -> ${dst}`);
{ const n = d.readUInt32BE(12); let o = 0x10; const lists = {}; for (let r = 1; r <= n; r++) { const c = d[o++]; lists[r] = [...d.subarray(o, o + c)]; o += c; }
  const rj = dst.replace(/_hit\.bin$/, '_rooms.json'); fs.writeFileSync(rj, JSON.stringify(lists) + '\n'); }

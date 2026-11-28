// CSR (03 74 sprite sheet) -> grayscale PNG.  node csr2png.mjs in.csr out.png [scale]
// Layout (see docs/SPRITES.md): 0x30 header, 0x200 table A (256 x u16 BE), then pixel pages.
// size 0x2230 = one 128x128 4bpp page (hi nibble = left pixel); 0x4230 = one 128x128 8bpp page
// (header u16@0x24 == 1); 0x6230 = three stacked 4bpp pages (128x384).
import fs from 'fs'; import zlib from 'zlib';
export function decodeCsr(buf) {
  if (buf[0] !== 3) throw new Error('not CSR'); // u16 @0 is a version (0x374,0x388,0x392,0x396), not a fixed magic
  const bpp8 = buf[0x24] === 1; // byte 0x24: 0 = 4bpp, 1 = 8bpp (u16 reads 0x100); 0x25 = 0|2 (unknown)
  const body = buf.subarray(0x230);
  const W = 128, H = bpp8 ? body.length / 128 : body.length / 64;
  const px = new Uint8Array(W * H);
  if (bpp8) px.set(body.subarray(0, W * H));
  else for (let i = 0; i < W * H / 2; i++) { px[2*i] = body[i] >> 4; px[2*i+1] = body[i] & 15; }
  const tableA = []; for (let i = 0; i < 256; i++) tableA.push(buf.readUInt16BE(0x30 + 2*i));
  return { W, H, bpp: bpp8 ? 8 : 4, px, tableA };
}
const crcT = new Uint32Array(256).map((_, n) => { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c >>> 0; });
const crc = b => { let c = ~0; for (const x of b) c = crcT[(c ^ x) & 255] ^ (c >>> 8); return ~c >>> 0; };
const chunk = (t, d) => { const o = Buffer.alloc(12 + d.length); o.writeUInt32BE(d.length); o.write(t, 4); d.copy(o, 8); o.writeUInt32BE(crc(o.subarray(4, 8 + d.length)), 8 + d.length); return o; };
export function grayPng(w, h, px) {
  const raw = Buffer.alloc((w + 1) * h); for (let y = 0; y < h; y++) raw.set(px.subarray(y*w, y*w+w), y*(w+1)+1);
  const ih = Buffer.alloc(13); ih.writeUInt32BE(w); ih.writeUInt32BE(h, 4); ih[8] = 8; ih[9] = 0;
  return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]), chunk('IHDR', ih), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}
if (process.argv[1].endsWith('csr2png.mjs')) {
  const [,, inp, out] = process.argv;
  const c = decodeCsr(fs.readFileSync(inp)); const k = c.bpp === 4 ? 17 : 1;
  fs.writeFileSync(out, grayPng(c.W, c.H, c.px.map(v => v * k)));
  console.log(`${inp}: ${c.W}x${c.H} ${c.bpp}bpp`);
}

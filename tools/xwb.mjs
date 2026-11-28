// XACT wave bank (XWB, Xbox 360 big-endian, version 44/46) parser + decoder wrapper.
// Usage: node tools/xwb.mjs <file.xwb>            -> print entries
//        node tools/xwb.mjs <file.xwb> <outdir>   -> decode every entry to <outdir>/<bank>_<idx>.ogg (needs ffmpeg in PATH)
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';

export function parseXwb(buf) {
  const tag = buf.toString('latin1', 0, 4);
  if (tag === 'WBND') throw new Error('little-endian XWB not supported');
  if (tag !== 'DNBW') throw new Error('not an XWB: ' + tag);
  const r = (o) => buf.readUInt32BE(o);
  const version = r(4), hdrVersion = r(8);
  const seg = [];
  for (let i = 0; i < 5; i++) seg.push({ off: r(12 + i * 8), len: r(16 + i * 8) });
  const [bd, em, st, en, wd] = seg;
  const flags = r(bd.off), count = r(bd.off + 4);
  const bankName = buf.toString('latin1', bd.off + 8, bd.off + 72).replace(/\0.*$/s, '');
  const metaSize = r(bd.off + 72), nameSize = r(bd.off + 76), align = r(bd.off + 80);
  const entries = [];
  for (let i = 0; i < count; i++) {
    const o = em.off + i * metaSize;
    const fd = r(o), fmt = r(o + 4);
    const e = {
      index: i,
      duration: fd >>> 4, // samples
      codec: fmt & 3, // 0 PCM, 1 XMA, 2 ADPCM, 3 WMA
      channels: (fmt >>> 2) & 7,
      rate: (fmt >>> 5) & 0x3ffff, // used as-is (XACT/vgmstream do the same); not always a standard rate, e.g. 47999, 22107
      blockAlign: (fmt >>> 23) & 0xff,
      bits: (fmt >>> 31) & 1 ? 16 : 8,
      offset: wd.off + r(o + 8),
      length: r(o + 12),
      loopStart: r(o + 16),
      loopLength: r(o + 20),
    };
    if (en.len) e.name = buf.toString('latin1', en.off + i * nameSize, en.off + (i + 1) * nameSize).replace(/\0.*$/s, '');
    entries.push(e);
  }
  // seek table: u32 count, then cumulative sample counts per 64KB XMA block (per entry)
  return { version, hdrVersion, flags, bankName, align, entries, seekOff: st.off, seekLen: st.len };
}

const w16 = (n) => { const b = Buffer.alloc(2); b.writeUInt16LE(n); return b; };
const w32 = (n) => { const b = Buffer.alloc(4); b.writeUInt32LE(n >>> 0); return b; };

// Wrap raw XMA2 packets in a RIFF/WAVE (fmt 0x166) so ffmpeg's xma2 decoder can read them.
export function xma2Riff(data, e) {
  const BLOCK = 0x10000;
  const blocks = Math.ceil(data.length / BLOCK);
  const mask = e.channels === 1 ? 4 : 3;
  const ext = Buffer.concat([
    w16(1), w32(mask), w32(e.duration), w32(BLOCK), w32(0), w32(e.duration),
    w32(0), w32(0), Buffer.from([0, 4]), w16(blocks),
  ]);
  const fmt = Buffer.concat([w16(0x166), w16(e.channels), w32(e.rate), w32(e.rate * e.channels * 2), w16(e.channels * 2), w16(16), w16(ext.length), ext]);
  const padded = Buffer.concat([data, Buffer.alloc(blocks * BLOCK - data.length)]);
  const body = Buffer.concat([Buffer.from('WAVE'), Buffer.from('fmt '), w32(fmt.length), fmt, Buffer.from('data'), w32(padded.length), padded]);
  return Buffer.concat([Buffer.from('RIFF'), w32(body.length), body]);
}

export function entryToWav(buf, e) {
  const data = buf.subarray(e.offset, e.offset + e.length);
  if (e.codec === 1) return { kind: 'xma2', data: xma2Riff(data, e) };
  if (e.codec === 0) { // PCM, big-endian 16-bit -> little-endian WAV
    const d = Buffer.from(data);
    if (e.bits === 16) d.swap16();
    const h = Buffer.concat([Buffer.from('RIFF'), w32(36 + d.length), Buffer.from('WAVEfmt '), w32(16), w16(1), w16(e.channels), w32(e.rate), w32(e.rate * e.channels * e.bits / 8), w16(e.channels * e.bits / 8), w16(e.bits), Buffer.from('data'), w32(d.length)]);
    return { kind: 'pcm', data: Buffer.concat([h, d]) };
  }
  throw new Error('codec ' + e.codec + ' unsupported');
}

export function decodeToOgg(wavBuf, outPath, trim, quality = 5) {
  const r = spawnSync('ffmpeg', ['-v', 'error', '-y', '-i', 'pipe:0', '-af', `atrim=end_sample=${trim}`, '-c:a', 'libvorbis', '-q:a', String(quality), outPath], { input: wavBuf, maxBuffer: 1 << 28 });
  if (r.status !== 0) throw new Error('ffmpeg failed: ' + outPath + ' ' + String(r.stderr).slice(0, 300));
}

if (import.meta.url === `file://${process.argv[1]}` || process.argv[1]?.endsWith('xwb.mjs')) {
  const [, , file, outdir] = process.argv;
  const buf = fs.readFileSync(file);
  const x = parseXwb(buf);
  console.log(`${x.bankName} v${x.version} entries=${x.entries.length}`);
  for (const e of x.entries) console.log(JSON.stringify(e));
  if (outdir) {
    fs.mkdirSync(outdir, { recursive: true });
    for (const e of x.entries) {
      const out = path.join(outdir, `${x.bankName}_${String(e.index).padStart(3, '0')}.ogg`);
      decodeToOgg(entryToWav(buf, e).data, out, e.duration);
    }
  }
}

// Minimal LZX decoder (MS-CAB flavour, as used by XEX2 "normal" compression and XEX delta patches).
// frame(): one frame (<=32 KiB output) per call with its own input chunk (XEX normal compression).
// stream(): one continuous bitstream of many frames (XEX delta patch records, libmspack lzxd semantics).
export class Lzx {
  constructor(windowBits = 15) {
    this.slots = { 15: 30, 16: 32, 17: 34, 18: 36, 19: 38, 20: 42, 21: 50 }[windowBits]; // libmspack position_slots (only 15 verified)
    if (!this.slots) throw new Error('bad LZX window bits ' + windowBits);
    this.mainSyms = 256 + (this.slots << 3);
    this.extra = []; this.base = [];
    for (let i = 0, j = 0; i <= 50; i += 2) { this.extra[i] = this.extra[i + 1] = j; if (i !== 0 && j < 17) j++; }
    for (let i = 0, j = 0; i <= 51; i++) { this.base[i] = j; j += 1 << this.extra[i]; }
    this.R0 = this.R1 = this.R2 = 1;
    this.mainLen = new Uint8Array(this.mainSyms); this.lenLen = new Uint8Array(249);
    this.headerRead = false; this.intelSize = 0; this.intelPos = 0;
    this.blockType = 0; this.blockRemaining = 0; this.alignedLen = new Uint8Array(8);
    this.out = null; this.outPos = 0;
  }
  static build(lens) { // canonical huffman -> {count, symbols}
    const n = lens.length, count = new Uint16Array(17), offs = new Uint16Array(17), symbols = new Uint16Array(n);
    for (const l of lens) count[l]++;
    count[0] = 0; for (let i = 1; i < 16; i++) offs[i + 1] = offs[i] + count[i];
    for (let s = 0; s < n; s++) if (lens[s]) symbols[offs[lens[s]]++] = s;
    return { count, symbols };
  }
  // decode one frame: input = compressed chunk bytes, outLen = bytes to produce; out buffer must be shared (whole image)
  frame(inp, out, outStart, outLen) { this.inp = inp; this.ip = 0; this.bits = 0; this.nb = 0; this._frame(out, outStart, outLen); }
  // decode outLen bytes from one continuous LZX stream in 32 KiB frames; out[outStart - k] may hold reference (window) data
  stream(inp, out, outStart, outLen) {
    this.inp = inp; this.ip = 0; this.bits = 0; this.nb = 0;
    for (let p = 0; p < outLen; p += 0x8000) {
      this._frame(out, outStart + p, Math.min(0x8000, outLen - p));
      const drop = this.nb & 15; this.bits = (this.bits << drop) >>> 0; this.nb -= drop; // realign to 16 bits after each frame
    }
  }
  _frame(out, outStart, outLen) {
    const inp = this.inp; let ip = this.ip, bits = this.bits, nb = this.nb;
    const fill = () => { while (nb <= 16) { const w = ip + 1 < inp.length ? inp[ip] | (inp[ip + 1] << 8) : 0; ip += 2; bits = (bits | (w << (16 - nb))) >>> 0; nb += 16; } };
    // bits: left-aligned in 32-bit window (use >>> for unsigned)
    const peekless = n => { fill(); const v = (bits >>> (32 - n)); bits = (bits << n) >>> 0; nb -= n; return v; };
    const rb = n => n === 0 ? 0 : peekless(n);
    const hd = (t) => { // canonical decode, bit by bit
      let code = 0, first = 0, index = 0;
      for (let l = 1; l <= 16; l++) { code |= rb(1); const c = t.count[l]; if (code - c < first) return t.symbols[index + (code - first)]; index += c; first += c; first <<= 1; code <<= 1; }
      throw new Error('bad huffman code');
    };
    const readLens = (lens, first, last) => {
      const pl = new Uint8Array(20); for (let i = 0; i < 20; i++) pl[i] = rb(4);
      const pt = Lzx.build(pl);
      for (let x = first; x < last;) {
        let z = hd(pt);
        if (z === 17) { let y = rb(4) + 4; while (y--) lens[x++] = 0; }
        else if (z === 18) { let y = rb(5) + 20; while (y--) lens[x++] = 0; }
        else if (z === 19) { let y = rb(1) + 4; z = hd(pt); z = lens[x] - z; if (z < 0) z += 17; while (y--) lens[x++] = z; }
        else { z = lens[x] - z; if (z < 0) z += 17; lens[x++] = z; }
      }
    };
    let pos = outStart; const end = outStart + outLen;
    if (!this.headerRead) { if (rb(1)) { const hi = rb(16), lo = rb(16); this.intelSize = (hi * 65536 + lo) >>> 0; } this.headerRead = true; }
    while (pos < end) {
      if (this.blockRemaining === 0) {
        this.blockType = rb(3); const hi = rb(16), lo = rb(8); this.blockRemaining = (hi << 8) | lo;
        if (this.blockType === 2) { for (let i = 0; i < 8; i++) this.alignedLen[i] = rb(3); this.alignedT = Lzx.build(this.alignedLen); }
        if (this.blockType === 1 || this.blockType === 2) {
          readLens(this.mainLen, 0, 256); readLens(this.mainLen, 256, this.mainSyms); this.mainT = Lzx.build(this.mainLen);
          readLens(this.lenLen, 0, 249); this.lenT = Lzx.build(this.lenLen);
        } else if (this.blockType === 3) { // uncompressed: realign to the byte stream, then R0..R2, then raw bytes
          fill(); if (nb > 16) ip -= 2; bits = 0; nb = 0;
          this.R0 = inp.readUInt32LE(ip); this.R1 = inp.readUInt32LE(ip + 4); this.R2 = inp.readUInt32LE(ip + 8); ip += 12;
          this.blockOdd = this.blockRemaining & 1;
        } else throw new Error('bad block type ' + this.blockType);
      }
      let take = Math.min(this.blockRemaining, end - pos);
      this.blockRemaining -= take;
      if (this.blockType === 3) {
        inp.copy(out, pos, ip, ip + take); ip += take; pos += take;
        if (this.blockRemaining === 0 && this.blockOdd) ip++;
        continue;
      }
      while (take > 0) {
        let s = hd(this.mainT);
        if (s < 256) { out[pos++] = s; take--; continue; }
        s -= 256; let len = s & 7; if (len === 7) len += hd(this.lenT); len += 2;
        const slot = s >> 3; let off;
        if (slot === 0) off = this.R0;
        else if (slot === 1) { off = this.R1; this.R1 = this.R0; this.R0 = off; }
        else if (slot === 2) { off = this.R2; this.R2 = this.R0; this.R0 = off; }
        else {
          const eb = slot >= 36 ? 17 : this.extra[slot]; let vb, ab;
          if (this.blockType === 2 && eb >= 3) { vb = rb(eb - 3) << 3; ab = hd(this.alignedT); off = this.base[slot] - 2 + vb + ab; }
          else if (this.blockType === 2 && eb === 3) { off = this.base[slot] - 2 + hd(this.alignedT); }
          else off = this.base[slot] - 2 + (eb ? rb(eb) : 0);
          this.R2 = this.R1; this.R1 = this.R0; this.R0 = off;
        }
        if (len > take) { // match crossing the block boundary is not allowed in LZX; frame boundary may split though
          // copy only what fits in the frame, remainder would continue in next frame (rare) - not supported
          if (pos + len > end) throw new Error('match crosses frame');
        }
        for (let i = 0; i < len; i++, pos++) out[pos] = out[pos - off];
        take -= len;
      }
    }
    // E8 translation
    if (this.intelSize && outLen > 10) {
      let i = outStart; const stop = end - 10; let cur = this.intelPos;
      while (i < stop) {
        if (out[i++] !== 0xe8) { cur++; continue; }
        const abs = out[i] | (out[i + 1] << 8) | (out[i + 2] << 16) | (out[i + 3] << 24);
        if (abs >= -cur && abs < this.intelSize) {
          const rel = abs >= 0 ? abs - cur : abs + this.intelSize;
          out[i] = rel & 255; out[i + 1] = (rel >> 8) & 255; out[i + 2] = (rel >> 16) & 255; out[i + 3] = (rel >>> 24) & 255;
        }
        i += 4; cur += 5;
      }
    }
    this.intelPos += outLen;
    this.ip = ip; this.bits = bits; this.nb = nb;
  }
}

// Final XACT gain of a cue in dB = cue sound volume + its category and every parent category (docs/AUDIO.md "DHD_Sound.xgs": sum of dB up the chain).
// man = assets/audio/manifest.json (cues with volumeDb + category index, categories with parent + volumeDb).
export function cueGainDb(man, cue) {
  let db = cue.volumeDb ?? 0, i = cue.category;
  for (let n = 0; Number.isInteger(i) && i >= 0 && n < 8; n++) { const c = man.categories?.[i]; if (!c) break; db += c.volumeDb ?? 0; i = c.parent; }
  return +db.toFixed(3);
}
export const cueGainByName = (man) => { const m = {}; for (const c of man.cues) m[c.name] = cueGainDb(man, c); return m; };

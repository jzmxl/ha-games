'use strict';
/* Turns "what should be on the table" into movement. Knows nothing about drawing.
   A thing: { id, m model, t material, p [x,y,z], r [x,y,z] turn, s size, hop, in, out, walk, wait } */
(() => {
const A = globalThis.A ||= {}, FPS = 30, lerp = (a, b, t) => a + (b - a) * t, ease = t => (t < 0.5 ? 2 * t * t : 1 - (2 - 2 * t) ** 2 / 2), out = t => 1 - (1 - t) ** 3;
const flat = n => [...n.p, ...(n.r || [0, 0, 0]), n.s ?? 1];
/* one bounce after a fall */
const fall = t => { const k = 0.62; if (t < k) return (t / k) ** 2; const u = (t - k) / (1 - k); return u < 0.65 ? 1 - 0.1 * (1 - (u / 0.325 - 1) ** 2) : 1 - 0.02 * (1 - ((u - 0.65) / 0.175 - 1) ** 2); };
A.Director = class {
  constructor() { this.now = new Map(); }
  /* where a thing is at this moment, for picking up mid-drag */
  at(id) { const n = this.now.get(id); return n && n.held ? n.held : n && n.p; }
  hold(id, p) { const n = this.now.get(id); if (n) n.held = p; }
  set(list, { calm = false, fresh = false } = {}) {
    const next = new Map(list.map(n => [n.id, n])), put = [], gone = [], tracks = [], ev = []; let end = 0;
    const track = (id, wait, d, f) => { const n = Math.max(1, Math.round(d * FPS)), k = []; for (let i = 0; i <= n; i++) k.push(wait + d * i / n, ...f(i / n)); tracks.push({ id, k, d: wait + d }); end = Math.max(end, wait + d); };
    for (const [id, o] of this.now) if (!next.has(id)) { let d = 0; if (o.out && !calm && !fresh) { const w = o.out.wait || 0, a = flat(o), kind = o.out.k; d = w + 0.32; track(id, w, 0.32, t => { const b = a.slice(); if (kind === 'lift') { b[1] += out(t) * 1.6; b[6] = a[6] * (1 - ease(t)); } else if (kind === 'sink') { b[1] -= t * t * 1.2; b[6] = a[6] * (1 - t * 0.4); } else b[6] = a[6] * (1 - ease(t)); return b; }); } gone.push({ id, d }); }
    for (const n of list) {
      const o = this.now.get(n.id), z = flat(n), w = n.wait || 0;
      if (!o) { put.push(n); if (n.in && !calm && !fresh) { const { k, from, d = 0.3, fx, pow = 0.6 } = n.in; if (k === 'pop') track(n.id, w, d, t => { const b = z.slice(); b[6] = z[6] * Math.max(0.001, t < 0.7 ? out(t / 0.7) * 1.15 : 1.15 - 0.15 * ease((t - 0.7) / 0.3)); return b; }); else { const f = [...from, ...z.slice(3)]; if (n.in.r) for (let i = 0; i < 3; i++) f[3 + i] = n.in.r[i]; track(n.id, w, d, t => { const u = k === 'drop' ? fall(t) : k === 'fly' ? t : ease(t), b = z.map((q, i) => lerp(f[i], q, u)); if (n.in.arc) b[1] += Math.sin(Math.PI * t) * n.in.arc; return b; }); if (fx) { ev.push([w + d * (k === 'drop' ? 0.62 : 1), fx, pow]); if (k === 'drop') ev.push([w + d * 0.87, fx, pow * 0.3]); } } } }
      else {
        if (o.m !== n.m || o.t !== n.t) put.push(n); const a = o.held ? [...o.held, ...flat(o).slice(3)] : flat(o), moved = a.some((q, i) => Math.abs(q - z[i]) > 1e-4);
        if (moved && !calm && !fresh) {
          if (n.walk && n.walk.length) { const S = n.step || 0.17; let q = a; n.walk.forEach(([x, zz, kind], i) => { const from = q, to = [x, z[1], zz, ...z.slice(3)], slide = kind === 'slide', d = slide ? 0.75 : S, w0 = w + i * S + (slide ? 0.22 : 0); track(n.id, w0, d, t => { const u = slide ? ease(t) : t, b = from.map((g, j) => lerp(g, to[j], u)); b[1] = z[1] + (slide ? 0.18 : Math.sin(Math.PI * t) * 0.42); return b; }); ev.push([w0 + d, slide ? 'slide' : 'step', 0.35]); q = to; }); const w1 = tracks[tracks.length - 1].d; if (Math.abs(q[0] - z[0]) + Math.abs(q[2] - z[2]) + Math.abs(q[6] - z[6]) > 1e-3) track(n.id, w1, 0.16, t => q.map((g, j) => lerp(g, z[j], ease(t)))); }
          else { const L = Math.hypot(z[0] - a[0], z[2] - a[2]), d = n.d || (o.held ? 0.14 : Math.min(0.55, 0.24 + L * 0.045)), hop = o.held ? 0 : n.hop ?? 0; track(n.id, w, d, t => { const u = ease(t), b = a.map((g, j) => lerp(g, z[j], u)); b[1] += Math.sin(Math.PI * u) * hop; return b; }); if (n.fx && L > 0.05) ev.push([w + d, n.fx, n.pow ?? 0.7]); }
        } else if (moved) put.push(n);
      }
      if (n.roll && !calm && !fresh) { const a = n.roll, d = 0.72; track(n.id, w, d, t => { const u = out(t), k = 1 - u, b = z.slice(); b[0] += a[0] * k; b[2] += a[1] * k; b[1] += Math.abs(Math.sin(t * Math.PI * 2.6)) * 1.5 * (1 - t) ** 1.4; b[3] += k * 11; b[4] += k * 5; b[5] += k * 8; return b; }); ev.push([w + 0.2, 'clatter', 0.7], [w + 0.45, 'clatter', 0.45], [w + 0.64, 'clatter', 0.25]); }
      if (n.once) { gone.push({ id: n.id, d: w + (n.in ? n.in.d || 0.3 : 0) + (n.stay || 0) }); this.now.delete(n.id); continue; }
      this.now.set(n.id, { ...n, held: null });
    }
    for (const g of gone) this.now.delete(g.id);
    /* a thing's tracks one after another become one */
    const joined = new Map(); for (const t of tracks) { const j = joined.get(t.id); if (j) { j.k.push(...t.k); j.d = Math.max(j.d, t.d); } else joined.set(t.id, t); }
    return { put, gone, tracks: [...joined.values()], ev: ev.sort((a, b) => a[0] - b[0]), d: end };
  }
};
/* Where the camera goes so a box fits the picture. box: [x0,x1,y0,y1,z0,z1], up: degrees above the table. */
A.camera = (box, up, aspect, fov = 28) => {
  const a = up * Math.PI / 180, c = Math.cos(a), s = Math.sin(a), T = Math.tan(fov * Math.PI / 360), P = []; for (const x of box.slice(0, 2)) for (const y of box.slice(2, 4)) for (const z of box.slice(4, 6)) P.push([x, y, z]);
  const mid = [(box[0] + box[1]) / 2, (box[2] + box[3]) / 2, (box[4] + box[5]) / 2]; let d = 40, sx = 0, sy = 0; /* camera looks along (0,-s,-c); right is x; up is (0,c,-s) */
  for (let k = 0; k < 24; k++) { let l = 1e9, r = -1e9, b = 1e9, t = -1e9; for (const p of P) { const q = [p[0] - mid[0], p[1] - mid[1], p[2] - mid[2]], X = q[0] - sx, Y = q[1] * c - q[2] * s - sy, Z = d - (q[1] * s + q[2] * c); const u = X / (Z * T * aspect), v = Y / (Z * T); l = Math.min(l, u); r = Math.max(r, u); b = Math.min(b, v); t = Math.max(t, v); } sx += (l + r) / 2 * d * T * aspect * 0.9; sy += (b + t) / 2 * d * T * 0.9; d *= 1 + (Math.max((r - l) / 2, (t - b) / 2) - 0.985) * 0.8; }
  const at = [mid[0] + sx, mid[1] + sy * c, mid[2] - sy * s]; return { at, from: [at[0], at[1] + s * d, at[2] + c * d], up: [0, c, -s], fov };
};
})();

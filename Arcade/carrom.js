'use strict';
/* Carrom. Millimetres from the middle of the board, y pointing down. Seat 0 (white) shoots from the bottom.
   Only + - * / and square roots are used, so every phone works out exactly the same shot. */
(() => {
const HALF = 370, PR = 15.9, SR = 20.6, POC = 349, HOLE = 27, BASE = 253, REACH = 205, DT = 1 / 240, SLOW = 1150, MS = 2.7;
const POCK = [[-POC, -POC], [POC, -POC], [POC, POC], [-POC, POC]];
const kind = i => (i === 0 ? 2 : i < 10 ? 0 : 1); // 0 white, 1 black, 2 the queen
const set = () => { // queen in the middle, six round her, twelve round them
  const p = [[0, 0]], a = [], b = [], C = [[1, 0], [0.5, 0.8660254], [-0.5, 0.8660254], [-1, 0], [-0.5, -0.8660254], [0.5, -0.8660254]], d = PR * 2 + 0.3;
  for (let i = 0; i < 6; i++) { a.push([C[i][0] * d, C[i][1] * d]); b.push([C[i][0] * 2 * d, C[i][1] * 2 * d]); const j = (i + 1) % 6; b.push([(C[i][0] + C[j][0]) * d, (C[i][1] + C[j][1]) * d]); }
  const w = [], k = []; a.forEach((q, i) => (i % 2 ? k : w).push(q)); b.forEach((q, i) => (i % 2 ? k : w).push(q)); // 9 and 9
  return [...p, ...w, ...k].map(q => [Math.round(q[0] * 100) / 100, Math.round(q[1] * 100) / 100]);
};
/* Runs a shot. Returns where everything ends up, what went down, and (if asked) every frame. */
const run = (P, s, film) => {
  const X = [], Y = [], U = [], V = [], R = [], M = [], on = [];
  for (let i = 0; i < 19; i++) { const q = P[i]; X.push(q ? q[0] : 0); Y.push(q ? q[1] : 0); U.push(0); V.push(0); R.push(PR); M.push(1); on.push(!!q); }
  X.push(s[0]); Y.push(s[1]); U.push(s[2]); V.push(s[3]); R.push(SR); M.push(MS); on.push(true);
  const down = [], frames = [], ev = []; let k = 0, first = -1;
  const snap = () => { const f = []; for (let i = 0; i < 20; i++) f.push(on[i] ? Math.round(X[i] * 10) : 9999, on[i] ? Math.round(Y[i] * 10) : 9999); frames.push(f); };
  if (film) snap();
  for (; k < 2400; k++) {
    let moving = false;
    for (let i = 0; i < 20; i++) {
      if (!on[i]) continue; const v2 = U[i] * U[i] + V[i] * V[i]; if (v2 === 0) continue;
      const v = Math.sqrt(v2), n = v - SLOW * DT; if (n <= 0) { U[i] = 0; V[i] = 0; continue; }
      moving = true; U[i] *= n / v; V[i] *= n / v; X[i] += U[i] * DT; Y[i] += V[i] * DT;
      const L = HALF - R[i]; let hit = 0;
      if (X[i] > L) { X[i] = 2 * L - X[i]; hit = U[i]; U[i] *= -0.72; } else if (X[i] < -L) { X[i] = -2 * L - X[i]; hit = -U[i]; U[i] *= -0.72; }
      if (Y[i] > L) { Y[i] = 2 * L - Y[i]; hit = V[i]; V[i] *= -0.72; } else if (Y[i] < -L) { Y[i] = -2 * L - Y[i]; hit = -V[i]; V[i] *= -0.72; }
      if (film && hit > 250) ev.push([Math.round(k / 4), 0, Math.min(1, Math.round(hit / 25) / 100)]);
      for (const h of POCK) { const a = X[i] - h[0], b = Y[i] - h[1]; if (a * a + b * b < HOLE * HOLE) { on[i] = false; down.push(i); if (film) ev.push([Math.round(k / 4), 2, 1]); break; } }
    }
    if (!moving) break;
    for (let i = 0; i < 20; i++) {
      if (!on[i]) continue; const mi = U[i] !== 0 || V[i] !== 0;
      for (let j = i + 1; j < 20; j++) {
        if (!on[j] || (!mi && U[j] === 0 && V[j] === 0)) continue;
        const a = X[j] - X[i]; const r = R[i] + R[j]; if (a > r || a < -r) continue; const b = Y[j] - Y[i], d2 = a * a + b * b; if (d2 >= r * r || d2 === 0) continue;
        const d = Math.sqrt(d2), nx = a / d, ny = b / d, w = M[i] + M[j], o = r - d; X[i] -= nx * o * M[j] / w; Y[i] -= ny * o * M[j] / w; X[j] += nx * o * M[i] / w; Y[j] += ny * o * M[i] / w;
        const c = (U[i] - U[j]) * nx + (V[i] - V[j]) * ny; if (c <= 0) continue; const J = 1.92 * c * M[i] * M[j] / w; U[i] -= J / M[i] * nx; V[i] -= J / M[i] * ny; U[j] += J / M[j] * nx; V[j] += J / M[j] * ny;
        if (j === 19 && first < 0) first = i; if (film && c > 120) ev.push([Math.round(k / 4), 1, Math.min(1, Math.round(c / 25) / 100)]);
      }
    }
    if (film && k % 4 === 3) snap();
  }
  if (film) snap();
  const left = []; for (let i = 0; i < 19; i++) left.push(on[i] ? [Math.round(X[i] * 100) / 100, Math.round(Y[i] * 100) / 100] : null);
  return { left, down, first, frames, ev };
};
const free = (P, x, y, r) => P.every(q => { if (!q) return true; const a = q[0] - x, b = q[1] - y; return a * a + b * b > (PR + r) * (PR + r); });
const back = (P, i) => { for (let ring = 0; ring < 9; ring++) for (let k = 0; k < Math.max(1, ring * 6); k++) { const a = k / Math.max(1, ring * 6) * 6.283185307, x = Math.round(Math.cos(a) * ring * 34), y = Math.round(Math.sin(a) * ring * 34); if (free(P, x, y, PR + 0.5)) { P[i] = [x, y]; return; } } P[i] = [0, 0]; };
const count = (P, c) => { let n = 0; P.forEach((q, i) => { if (q && kind(i) === c) n++; }); return n; };
const PTS = [20, 10, 50], yOf = t => (t ? -BASE : BASE);
const slot = (g, x) => { for (let d = 0; d <= REACH * 2; d += 3) for (const s of [1, -1]) { const v = x + d * s; if (v >= -REACH && v <= REACH && free(g.p, v, yOf(g.t), SR + 0.3)) return Math.round(v); } return 0; };
A.add('carrom', {
  title: 'Carrom', note: 'Flick, pot and cover the queen', icon: 'carrom', seats: [2, 2], swap: true, invite: 'Play me at carrom.', levels: ['easy', 'medium', 'hard'],
  colours: ['White', 'Black'],
  opts: [{ k: 'pts', t: 'Rules', v: [[0, 'Classic'], [1, 'Points']], d: 0 }, A.BEST, { k: 'guide', t: 'Aiming line', n: 'Shows where the striker will go', d: true }],
  help: [['Shooting', 'Slide the striker along your line. Then touch the striker, pull back and let go, like a catapult. The further you pull, the harder it goes.'], ['Classic', 'Pot all nine of your own colour before the other player. Pot one of yours and you shoot again.'], ['The queen', 'The red queen has to go down before your last piece. After you pot her, pot one of yours in the same shot or the next to cover her, or she comes back.'], ['Fouls', 'Pot the striker and one of your potted pieces comes back, and your go ends. Pot their piece and it counts for them.'], ['Points', 'Pot anything: black is 10, white is 20, the queen is 50. Most points wins.']],
  /* p: where each piece is, or null once potted. q: who has the queen. cov: who still has to cover her */
  fresh: (o, n, st) => ({ p: set(), t: o.pts ? st : 0, q: -1, cov: -1, pt: [0, 0], m: 0, w: null, l: null, why: '' }),
  ok: g => A.sane(g, 2) && Array.isArray(g.p) && g.p.length === 19 && g.p.every(q => q === null || (Array.isArray(q) && q.length === 2 && q.every(v => typeof v === 'number' && Math.abs(v) <= HALF))) && A.int(g.q, -1, 1) && A.int(g.cov, -1, 1) && A.ints(g.pt, 2, -500, 500) && (g.l === null || (A.ints(g.l, 7, -9000, 9000))),
  moves: () => [],
  /* A shot is [striker x, speed across, speed down]. l: who, shot x3, how many of theirs went down, 1 for a foul, 1 if the queen went down */
  play: (g, v, { o }) => {
    if (g.w !== null || !A.ints(v, 3, -6000, 6000) || Math.abs(v[0]) > REACH || v[1] * v[1] + v[2] * v[2] > 5200 * 5200 || !(v[1] || v[2]) || !free(g.p, v[0], yOf(g.t), SR)) return null;
    const me = g.t, him = 1 - me, r = run(g.p, [v[0], yOf(me), v[1], v[2]]), P = r.left, foul = r.down.includes(19), dn = r.down.filter(i => i < 19), z = { ...g, p: P, pt: g.pt.slice(), m: g.m + 1, why: '' }; let again = false;
    if (o.pts) {
      if (foul) dn.forEach(i => back(P, i)); else { for (const i of dn) z.pt[me] += PTS[kind(i)]; again = dn.length > 0; }
      let rest = 0; P.forEach((q, i) => { if (q) rest += PTS[kind(i)]; }); const gap = z.pt[me] - z.pt[him]; if (Math.abs(gap) > rest) z.w = gap > 0 ? me : him; else if (!rest) z.w = -1;
      if (z.w !== null) z.why = 'pts';
    } else {
      const own = dn.filter(i => kind(i) === me), queen = dn.includes(0);
      if (foul) { own.forEach(i => back(P, i)); if (queen || g.cov === me) { back(P, 0); z.cov = -1; } const i = P.findIndex((q, k) => !q && kind(k) === me); if (i > 0) back(P, i); } else {
        if (queen) { if (own.length) z.q = me; else z.cov = me; } else if (g.cov === me) { z.cov = -1; if (own.length) z.q = me; else back(P, 0); }
        again = own.length > 0 || queen;
      }
      for (const s of [me, him]) if (!count(P, s) && z.w === null) { if (z.q >= 0) { z.w = s; z.why = 'clear'; } else { again = false; if (z.cov === s) { z.cov = -1; back(P, 0); } back(P, P.findIndex((q, k) => !q && kind(k) === s)); z.why = 'queen'; } }
    }
    z.l = [me, v[0], v[1], v[2], dn.filter(i => kind(i) === me).length, foul ? 1 : 0, dn.includes(0) ? 1 : 0]; if (z.w === null && !again) z.t = him;
    return z;
  },
  fx: (a, z) => z.w !== null ? 'win' : z.l[5] ? 'bad' : 'none', // the shot makes its own noises
  why: g => g.why === 'clear' ? 'All cleared' : '',
  say: (g, N, o) => { if (!g.l) return ''; const [w, , , , own, foul, q] = g.l, n = N[w]; if (foul) return `${n} potted the striker`; if (g.why === 'queen') return 'The queen has to go down first, so one comes back'; if (q && g.cov === w) return `${n} potted the queen and ${n === 'You' ? 'need' : 'needs'} to cover her`; if (q) return `${n} potted the queen`; return own && !o.pts ? `${n} potted ${own}` : ''; },
  prompt: (g, o) => g.cov === g.t ? 'Pot one of yours to cover the queen' : g.m === 0 ? 'Pull back from the striker and let go' : '',
  bot: (g, lv, o, rnd) => {
    const me = g.t, y0 = yOf(me), end = A.now() + (lv === 'easy' ? 250 : 900), T = []; const need = count(g.p, me) === 1 && g.q < 0 && !o.pts;
    g.p.forEach((q, i) => {
      if (!q) return; const k = kind(i); if (!o.pts && k === 1 - me) return; if (need && k === me && g.cov !== me) return;
      for (const h of POCK) {
        const dx = h[0] - q[0], dy = h[1] - q[1], d = Math.sqrt(dx * dx + dy * dy), gx = q[0] - dx / d * (PR + SR), gy = q[1] - dy / d * (PR + SR);
        for (let x = -200; x <= 200; x += 40) { const ax = gx - x, ay = gy - y0, a = Math.sqrt(ax * ax + ay * ay), cut = (ax * dx + ay * dy) / (a * d); if (cut < 0.35 || !free(g.p, x, y0, SR + 0.3)) continue; T.push([cut * 900 - a * 0.5 - d * 0.7 + (k === 2 ? 60 : 0), x, ax / a, ay / a, Math.min(4600, 1100 + (a + d * 1.5 / cut) * 2.6)]); }
      }
    });
    T.sort((a, z) => z[0] - a[0]); let best = null, top = -1e9;
    const val = z => { const own = z.l[4], b = P => count(P, 1 - me); let v = 0; if (z.w === me) return 1000; if (o.pts) v = (z.pt[me] - g.pt[me]) * 2; else v = own * 20 - (b(g.p) - b(z.p)) * 22 + (z.l[6] ? 25 : 0) + (z.q === me && g.q < 0 ? 25 : 0); return v - z.l[5] * 35 + (z.t === me ? 6 : 0); };
    for (const [e, x, ux, uy, sp] of T.slice(0, lv === 'easy' ? 5 : 40)) { const s = [x, Math.round(ux * sp), Math.round(uy * sp)], z = A.rules.carrom.play(g, s, { o }); if (z) { const v = val(z) + e / 200; if (v > top) { top = v; best = s; } if (z.w === me || (v > 18 && lv !== 'hard')) break; } if (A.now() > end) break; }
    if (!best) { const x = slot(g, Math.round(rnd() * 300 - 150)); best = [x, Math.round((rnd() - 0.5) * 900 - x * 3), me ? 3200 : -3200]; }
    const e = { easy: 0.05, medium: 0.018, hard: 0.003 }[lv] * (rnd() + rnd() - 1) * 1.6, k = 1 + (rnd() - 0.5) * (lv === 'hard' ? 0.02 : 0.12), c = 1 - e * e / 2;
    const s = [best[0], Math.round((best[1] * c - best[2] * e) * k), Math.round((best[1] * e + best[2] * c) * k)], f = 5190 / Math.max(5190, Math.sqrt(s[1] * s[1] + s[2] * s[2])); return [s[0], Math.trunc(s[1] * f), Math.trunc(s[2] * f)];
  },
  board: () => ({ half: HALF, pr: PR, sr: SR, poc: POC, hole: HOLE, base: BASE, reach: REACH }),
  film: (g, l, flip) => { const r = run(g.p, [l[1], yOf(l[0]), l[2], l[3]], true), s = flip ? -1 : 1; return { frames: r.frames.map(f => f.map(v => (v === 9999 ? v : v * s))), ev: r.ev }; },
  run, free, slot, count,
  view: (g, v) => { const s = v.side === 1 ? -1 : 1; return { flip: s < 0, p: g.p.map((q, i) => (q ? [i, kind(i), q[0] * s, q[1] * s] : null)).filter(Boolean), left: [count(g.p, 0), count(g.p, 1)], pt: g.pt, pts: !!v.o.pts, q: g.q, cov: g.cov, x: slot(g, 0) * s, guide: v.o.guide, l: g.l }; },
});
})();

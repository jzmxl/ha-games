'use strict';
/* Chess. Seat 0 is white. Moves are numbers: from * 64 + to, plus 4096 * piece for a promotion. */
(() => {
const P = '.PNBRQK', LET = c => { const i = P.indexOf(c.toUpperCase()); return c === '.' ? 0 : c === c.toUpperCase() ? i : -i; };
const M64 = [], M120 = new Array(120).fill(-1);
for (let i = 0; i < 64; i++) { M64[i] = 21 + (i % 8) + 10 * (i >> 3); M120[M64[i]] = i; }
const KN = [-21, -19, -12, -8, 8, 12, 19, 21], DI = [-11, -9, 9, 11], ST = [-10, -1, 1, 10], AL = [...DI, ...ST];
const START = 'rnbqkbnrpppppppp................................PPPPPPPPRNBQKBNR';
/* pos: b mailbox, s side (1 white, -1 black), c castling bits KQkq = 1 2 4 8, e en passant, k king squares */
const load = g => {
  const b = new Array(120).fill(9), k = { 1: 0, '-1': 0 };
  for (let i = 0; i < 64; i++) { const p = LET(g.b[i]); b[M64[i]] = p; if (p === 6) k[1] = M64[i]; if (p === -6) k[-1] = M64[i]; }
  return { b, k, s: g.t ? -1 : 1, c: g.c, e: g.e < 0 ? 0 : M64[g.e] };
};
const text = b => { let s = ''; for (let i = 0; i < 64; i++) { const p = b[M64[i]]; s += p < 0 ? P[-p].toLowerCase() : P[p]; } return s; };
const hit = (b, q, by) => { // is square q attacked by side `by`
  if (b[q + 9 * by] === by || b[q + 11 * by] === by) return true;
  for (let i = 0; i < 8; i++) { if (b[q + KN[i]] === 2 * by || b[q + AL[i]] === 6 * by) return true; }
  for (let i = 0; i < 8; i++) { const d = AL[i]; let t = q + d; while (b[t] === 0) t += d; const v = b[t] * by; if (v === 5 || v === (i < 4 ? 3 : 4)) return true; }
  return false;
};
/* Moves in the mailbox: from | to << 7 | promo << 14 | kind << 17 (1 en passant, 2 castle, 3 double step) */
const gen = (p, caps) => {
  const { b, s } = p, out = [];
  for (let i = 0; i < 64; i++) {
    const f = M64[i], v = b[f] * s;
    if (v <= 0 || v > 6) continue;
    if (v === 1) {
      const d = -10 * s, last = s === 1 ? 8 : 48, near = i >= last && i < last + 8;
      const put = (t, kd) => { if (near) for (const q of [5, 4, 3, 2]) out.push(f | t << 7 | q << 14); else out.push(f | t << 7 | kd << 17); };
      if (b[f + d] === 0 && (!caps || near)) { put(f + d, 0); const home = s === 1 ? 48 : 8; if (!caps && i >= home && i < home + 8 && b[f + 2 * d] === 0) put(f + 2 * d, 3); }
      for (const x of [d - 1, d + 1]) { const t = f + x, w = b[t] * s; if (w < 0 && w > -7) put(t, 0); else if (t === p.e && p.e) put(t, 1); }
      continue;
    }
    const D = v === 2 ? KN : v === 3 ? DI : v === 4 ? ST : AL;
    for (const d of D) { let t = f + d; for (;;) { const w = b[t]; if (w === 9 || w * s > 0) break; if (w || !caps) out.push(f | t << 7); if (w || v === 2 || v === 6) break; t += d; } }
    if (v === 6 && !caps) {
      const [K, Q] = s === 1 ? [1, 2] : [4, 8];
      if (p.c & (K | Q) && !hit(b, f, -s)) {
        if (p.c & K && b[f + 1] === 0 && b[f + 2] === 0 && b[f + 3] === 4 * s && !hit(b, f + 1, -s)) out.push(f | (f + 2) << 7 | 2 << 17);
        if (p.c & Q && b[f - 1] === 0 && b[f - 2] === 0 && b[f - 3] === 0 && b[f - 4] === 4 * s && !hit(b, f - 1, -s)) out.push(f | (f - 2) << 7 | 2 << 17);
      }
    }
  }
  return out;
};
const LOSE = new Array(120).fill(15); LOSE[95] = 12; LOSE[98] = 14; LOSE[91] = 13; LOSE[25] = 3; LOSE[28] = 11; LOSE[21] = 7;
const make = (p, m) => { // changes p and returns what's needed to undo it, or null if it leaves the king in check
  const b = p.b, s = p.s, f = m & 127, t = m >> 7 & 127, q = m >> 14 & 7, kd = m >> 17, v = b[f], u = { m, cap: b[t], c: p.c, e: p.e, v };
  b[t] = q ? q * s : v; b[f] = 0; p.e = 0;
  if (kd === 1) b[t + 10 * s] = 0; else if (kd === 3) p.e = f - 10 * s; else if (kd === 2) { if (t > f) { b[t + 1] = 0; b[t - 1] = 4 * s; } else { b[t - 2] = 0; b[t + 1] = 4 * s; } }
  if (v === 6 * s) p.k[s] = t;
  p.c &= LOSE[f] & LOSE[t]; p.s = -s;
  if (hit(b, p.k[s], -s)) { undo(p, u); return null; }
  return u;
};
const undo = (p, u) => {
  const b = p.b, s = p.s = -p.s, m = u.m, f = m & 127, t = m >> 7 & 127, kd = m >> 17;
  b[f] = u.v; b[t] = u.cap; p.c = u.c; p.e = u.e;
  if (kd === 1) b[t + 10 * s] = -s; else if (kd === 2) { if (t > f) { b[t + 1] = 4 * s; b[t - 1] = 0; } else { b[t - 2] = 4 * s; b[t + 1] = 0; } }
  if (u.v === 6 * s) p.k[s] = f;
};
const legal = p => gen(p).filter(m => { const u = make(p, m); if (u) undo(p, u); return u; });
const out = m => M120[m & 127] * 64 + M120[m >> 7 & 127] + (m >> 14 & 7) * 4096;
const hash = g => { let h = g.t + 7 + g.c * 31 + g.e * 977; for (let i = 0; i < 64; i++) h = (Math.imul(h, 31) + g.b.charCodeAt(i)) | 0; return h; };
const poor = b => { const l = b.replace(/[.kK]/g, ''); return !l || /^[bnBN]$/.test(l); };

/* ---- the bot ---- */
const VAL = [0, 100, 320, 330, 500, 900, 0];
const T = [null,
  [0, 0, 0, 0, 0, 0, 0, 0, 50, 50, 50, 50, 50, 50, 50, 50, 10, 10, 20, 30, 30, 20, 10, 10, 5, 5, 10, 25, 25, 10, 5, 5, 0, 0, 0, 20, 20, 0, 0, 0, 5, -5, -10, 0, 0, -10, -5, 5, 5, 10, 10, -20, -20, 10, 10, 5, 0, 0, 0, 0, 0, 0, 0, 0],
  [-50, -40, -30, -30, -30, -30, -40, -50, -40, -20, 0, 0, 0, 0, -20, -40, -30, 0, 10, 15, 15, 10, 0, -30, -30, 5, 15, 20, 20, 15, 5, -30, -30, 0, 15, 20, 20, 15, 0, -30, -30, 5, 10, 15, 15, 10, 5, -30, -40, -20, 0, 5, 5, 0, -20, -40, -50, -40, -30, -30, -30, -30, -40, -50],
  [-20, -10, -10, -10, -10, -10, -10, -20, -10, 0, 0, 0, 0, 0, 0, -10, -10, 0, 5, 10, 10, 5, 0, -10, -10, 5, 5, 10, 10, 5, 5, -10, -10, 0, 10, 10, 10, 10, 0, -10, -10, 10, 10, 10, 10, 10, 10, -10, -10, 5, 0, 0, 0, 0, 5, -10, -20, -10, -10, -10, -10, -10, -10, -20],
  [0, 0, 0, 0, 0, 0, 0, 0, 5, 10, 10, 10, 10, 10, 10, 5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, 0, 0, 0, 5, 5, 0, 0, 0],
  [-20, -10, -10, -5, -5, -10, -10, -20, -10, 0, 0, 0, 0, 0, 0, -10, -10, 0, 5, 5, 5, 5, 0, -10, -5, 0, 5, 5, 5, 5, 0, -5, 0, 0, 5, 5, 5, 5, 0, -5, -10, 5, 5, 5, 5, 5, 0, -10, -10, 0, 5, 0, 0, 0, 0, -10, -20, -10, -10, -5, -5, -10, -10, -20],
  [-30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30, -20, -30, -30, -40, -40, -30, -30, -20, -10, -20, -20, -20, -20, -20, -20, -10, 20, 20, 0, 0, 0, 0, 20, 20, 20, 30, 10, 0, 0, 10, 30, 20]];
const KE = []; for (let i = 0; i < 64; i++) { const x = i % 8, y = i >> 3; KE[i] = 40 - 12 * (Math.max(3 - x, x - 4, 0) + Math.max(3 - y, y - 4, 0)); }
const judge = p => {
  const b = p.b; let v = 0, big = 0, wb = 0, bb = 0;
  for (let i = 0; i < 64; i++) { const x = b[M64[i]]; if (!x) continue; const a = x > 0 ? x : -x; if (a === 6) continue; if (a > 1) big += VAL[a]; if (a === 3) { if (x > 0) wb++; else bb++; } v += x > 0 ? VAL[a] + T[a][i] : -VAL[a] - T[a][i ^ 56]; }
  const w = M120[p.k[1]], k = M120[p.k[-1]];
  if (big < 2600) { v += KE[w] - KE[k]; if (Math.abs(v) > 300) { // drive the bare king to the edge
    const far = Math.abs((w % 8) - (k % 8)) + Math.abs((w >> 3) - (k >> 3)); v += Math.sign(v) * (14 - far) * 4; } } else v += T[6][w] - T[6][k ^ 56];
  if (wb > 1) v += 30; if (bb > 1) v -= 30;
  return v * p.s;
};
const search = (g, secs, max, wild) => {
  const p = load(g), end = A.now() + secs * 1000, kill = [], hist = {}; let nodes = 0, late = false;
  const seen = new Set((g.r || []).filter((h, i, a) => a.indexOf(h) !== i));
  const order = (l, ply, best) => { const b = p.b, s = l.map(m => m === best ? 1e9 : b[m >> 7 & 127] ? 1e6 + 10 * VAL[Math.abs(b[m >> 7 & 127])] - VAL[Math.abs(b[m & 127])] / 10 : m >> 14 & 7 ? 9e5 : kill[ply] === m ? 8e5 : hist[m] || 0); return l.map((m, i) => [m, s[i]]).sort((a, z) => z[1] - a[1]).map(x => x[0]); };
  const tick = () => { if ((++nodes & 127) === 0 && A.now() > end) late = true; return late; };
  const quiet = (a, z, d) => {
    if (tick()) return 0;
    const v = judge(p); if (v >= z || d > 7) return v; if (v > a) a = v;
    for (const m of order(gen(p, true), 99)) { const c = Math.abs(p.b[m >> 7 & 127]); if (v + VAL[c] + 200 < a && !(m >> 14 & 7)) continue; const u = make(p, m); if (!u) continue; const x = -quiet(-z, -a, d + 1); undo(p, u); if (late) return 0; if (x >= z) return x; if (x > a) a = x; }
    return a;
  };
  const look = (d, a, z, ply) => {
    if (tick()) return 0;
    const check = hit(p.b, p.k[p.s], -p.s); if (check && ply < 12) d++;
    if (d <= 0) return quiet(a, z, 0);
    let any = false, best = -1e6;
    for (const m of order(gen(p), ply)) {
      const u = make(p, m); if (!u) continue;
      let v; if (!any || d < 2) v = -look(d - 1, -z, -a, ply + 1); else { v = -look(d - 1, -a - 1, -a, ply + 1); if (v > a && v < z) v = -look(d - 1, -z, -a, ply + 1); }
      any = true; undo(p, u); if (late) return 0;
      if (v > best) best = v; if (v > a) a = v;
      if (a >= z) { if (!u.cap) { kill[ply] = m; hist[m] = (hist[m] || 0) + d * d; } break; }
    }
    return any ? best : check ? ply - 30000 : 0;
  };
  let done = A.shuffle(legal(p), Math.random).map(m => [m, 0]);
  for (let d = 1; d <= max && done.length > 1; d++) {
    let a = -1e6; const l = [];
    for (const [m] of done) {
      const u = make(p, m); let v;
      const h = hash({ b: text(p.b), t: p.s === 1 ? 0 : 1, c: p.c, e: p.e ? M120[p.e] : -1 });
      if (seen.has(h)) v = 0; else if (wild) v = -look(d - 1, -1e6, 1e6, 1); else { v = l.length ? -look(d - 1, -a - 1, -a, 1) : -look(d - 1, -1e6, 1e6, 1); if (l.length && v > a) v = -look(d - 1, -1e6, -a, 1); }
      undo(p, u); if (late) break;
      l.push([m, v]); if (v > a) a = v;
    }
    if (late) { if (l.length > 1 && l[0]) { const b = l.reduce((x, y) => y[1] > x[1] ? y : x); done = [b, ...done.filter(x => x[0] !== b[0])]; } break; }
    done = l.sort((x, y) => y[1] - x[1]);
    if (done[0][1] > 29000) break;
  }
  return done;
};

const WHY = { mate: 'Checkmate', stale: 'Stalemate: no legal moves', slow: 'Fifty moves with no capture or pawn move', repeat: 'The same position came up three times', poor: 'Not enough pieces left to win' };
A.add('chess', {
  title: 'Chess', note: 'Checkmate the king', icon: 'chess', seats: [2, 2], invite: 'Play me at chess.', levels: ['easy', 'medium', 'hard', 'expert'], undo: true, draw: true,
  colours: ['White', 'Black'],
  opts: [{ k: 'clock', t: 'Clock for each player', v: [[0, 'None'], [3, '3 min'], [5, '5 min'], [10, '10 min']], d: 0 }, A.BEST],
  help: [['The aim', 'Trap the other king so it can’t escape. That’s checkmate.'], ['Moving', 'Tap a piece to see where it can go, then tap a square, or drag it. White goes first, and you swap sides each game.'], ['Special moves', 'Castling, en passant and choosing what a pawn becomes all work. To castle, move the king two squares.'], ['Draws', 'It’s a draw with no legal moves, not enough pieces, the same position three times, or fifty moves each with no capture or pawn move. You can also offer one.'], ['Clock', 'If you set a clock, it runs down only on your go. Run out and you lose.']],
  fresh: (o, n, st) => ({ b: START, t: 0, c: 15, e: -1, h: 0, m: 0, w: null, why: '', l: null, r: [], ck: o.clock ? [o.clock * 60000, o.clock * 60000] : null }),
  /* The starter plays white, so the sides swap instead of the first go. */
  swap: true,
  ok: (g, n) => A.sane(g, 2) && typeof g.b === 'string' && /^[.pnbrqkPNBRQK]{64}$/.test(g.b) && g.b.split('k').length === 2 && g.b.split('K').length === 2 && A.int(g.c, 0, 15) && A.int(g.e, -1, 63) && A.int(g.h, 0, 200) && (g.l === null || A.ints(g.l, 2, 0, 63)) && A.ints(g.r, -210, -2147483648, 2147483647) && (g.ck === null || A.ints(g.ck, 2, -99999, 9e6)),
  moves: g => g.w !== null ? [] : legal(load(g)).map(out),
  play: (g, v, x) => {
    if (g.w !== null) return null;
    const ck = g.ck && g.ck.slice(); if (ck) { ck[g.t] -= Math.round((x && x.took) || 0); if (v === 'flag' || ck[g.t] <= 0) return { ...g, ck, m: g.m + 1, w: 1 - g.t, why: 'time' }; }
    const p = load(g), m = gen(p).find(q => out(q) === v); if (!m || !make(p, m)) return null;
    const f = v >> 6 & 63, to = v & 63, cap = g.b[to] !== '.' || m >> 17 === 1, pawn = g.b[f].toLowerCase() === 'p';
    const z = { b: text(p.b), t: 1 - g.t, c: p.c, e: -1, h: cap || pawn ? 0 : g.h + 1, m: g.m + 1, w: null, why: '', l: [f, to], r: [], ck };
    if (p.e) { z.e = M120[p.e]; if (!legal(load(z)).some(q => q >> 17 === 1)) z.e = -1; } // only counts if it can be used
    z.r = z.h ? [...g.r, hash(z)] : [hash(z)];
    if (!legal(p).length) { const mate = hit(p.b, p.k[p.s], -p.s); z.w = mate ? g.t : -1; z.why = mate ? 'mate' : 'stale'; } else if (poor(z.b)) { z.w = -1; z.why = 'poor'; } else if (z.r.filter(h => h === z.r[z.r.length - 1]).length > 2) { z.w = -1; z.why = 'repeat'; } else if (z.h >= 100) { z.w = -1; z.why = 'slow'; }
    return z;
  },
  bare: g => ({ ...g, r: [], l: null }),
  fx: (a, z) => z.why === 'mate' ? 'win' : a.b.replace(/\./g, '').length > z.b.replace(/\./g, '').length ? 'jump' : 'place',
  why: g => WHY[g.why] || '',
  bot: (g, lv, o, rnd) => {
    const all = A.rules.chess.moves(g);
    if (lv === 'easy') { if (rnd() < 0.3) return A.pick(all, rnd); const r = search(g, 0.2, 1, true), t = r.filter(x => x[1] >= r[0][1] - 60); return out(A.pick(t, rnd)[0]); }
    if (lv === 'medium') { const r = search(g, 0.5, 2, true), t = r.filter(x => x[1] >= r[0][1] - 25); return out(A.pick(t, rnd)[0]); }
    return out(search(g, lv === 'hard' ? 0.8 : 2, lv === 'hard' ? 4 : 30)[0][0]);
  },
  view: (g, v) => {
    const p = load(g), to = {}; if (v.mine) for (const m of legal(p).map(out)) (to[m >> 6 & 63] ||= []).push(m);
    const lost = side => { const full = side ? 'ppppppppnnbbrrq' : 'PPPPPPPPNNBBRRQ'; let s = full; for (const c of g.b) { const i = s.indexOf(c); if (i >= 0) s = s.slice(0, i) + s.slice(i + 1); } return s; };
    return { flip: v.side === 1, b: g.b, l: g.l, to, check: hit(p.b, p.k[p.s], -p.s) ? M120[p.k[p.s]] : -1, lost: [lost(0), lost(1)] };
  },
  _: { load, gen, make, undo, legal, text },
});
})();

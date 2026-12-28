'use strict';
/* Ludo. Each counter is a step number: -1 in the yard, 0 to 50 round the track, 51 to 55 up the home lane, 56 home. */
(() => {
/* The 52 squares round the outside of a 15 by 15 board, from the first colour's start. */
const RING = [[1, 6], [2, 6], [3, 6], [4, 6], [5, 6], [6, 5], [6, 4], [6, 3], [6, 2], [6, 1], [6, 0], [7, 0], [8, 0], [8, 1], [8, 2], [8, 3], [8, 4], [8, 5], [9, 6], [10, 6], [11, 6], [12, 6], [13, 6], [14, 6], [14, 7], [14, 8], [13, 8], [12, 8], [11, 8], [10, 8], [9, 8], [8, 9], [8, 10], [8, 11], [8, 12], [8, 13], [8, 14], [7, 14], [6, 14], [6, 13], [6, 12], [6, 11], [6, 10], [6, 9], [5, 8], [4, 8], [3, 8], [2, 8], [1, 8], [0, 8], [0, 7], [0, 6]];
const LANE = [i => [1 + i, 7], i => [7, 1 + i], i => [13 - i, 7], i => [7, 13 - i]], YARD = [[0, 0], [9, 0], [9, 9], [0, 9]];
const SAFE = [0, 8, 13, 21, 26, 34, 39, 47];
const colour = (n, s) => n === 2 ? s * 2 : s;
const spot = (n, s, p) => (p < 0 || p > 50 ? -1 : (colour(n, s) * 13 + p) % 52); // square on the ring
const xy = (c, p, k) => { // the middle of a counter, in squares
  if (p < 0) { const [x, y] = YARD[c]; return [x + 2 + (k % 2) * 2, y + 2 + (k >> 1) * 2]; }
  if (p > 55) { const o = [[-0.75, 0], [0, -0.75], [0.75, 0], [0, 0.75]][c], a = (k - 1.5) * 0.42; return [7.5 + o[0] + (o[0] ? 0 : a), 7.5 + o[1] + (o[1] ? 0 : a)]; }
  const [x, y] = p > 50 ? LANE[c](p - 51) : RING[(c * 13 + p) % 52]; return [x + 0.5, y + 0.5];
};
const goes = (g, d) => { const l = []; g.p[g.t].forEach((p, i) => { if (p < 0 ? d === 6 : p + d <= 56) l.push(i); }); return l; };
A.add('ludo', {
  title: 'Ludo', note: 'Race your counters home', icon: 'ludo', seats: [2, 4], invite: 'Play me at Ludo.', levels: ['easy', 'medium', 'hard'], dice: true,
  opts: [{ k: 'tok', t: 'Counters each', v: [[2, '2, quicker'], [4, '4, full game']], d: 4 }, { k: 'out', t: 'Start with one out', n: 'Your first counter begins on the track', d: true }, A.TIMER],
  help: [['The aim', 'Get all your counters round the board and home before anyone else.'], ['Getting out', 'Roll a six to bring a counter out of the yard.'], ['Sixes', 'A six gives you another roll. Three in a row and you lose your go.'], ['Capturing', 'Land on someone else’s counter and it goes back to their yard, and you roll again. Counters on a starred square are safe.'], ['Getting home', 'You need the exact number to get home. Each counter you get home earns another roll.']],
  fresh: (o, n, st) => ({ p: Array.from({ length: n }, () => Array.from({ length: o.tok }, (_, i) => (o.out && !i ? 0 : -1))), t: st % n, d: 0, x: 0, m: 0, w: null, l: null, r: null }),
  ok: (g, n) => A.sane(g, n) && Array.isArray(g.p) && g.p.length === n && g.p.every(p => (p.length === 2 || p.length === 4) && A.ints(p, p.length, -1, 56)) && A.int(g.d, 0, 6) && A.int(g.x, 0, 3) && (g.l === null || A.ints(g.l, 6, -1, 56)) && (g.r === null || A.ints(g.r, 3, 0, 6)),
  moves: g => g.w !== null ? [] : g.d ? goes(g, g.d) : ['roll'],
  /* l: who, counter, from, to, captured seat, captured counter. r: who rolled, what, 1 if it couldn't be used */
  play: (g, v, { rnd }) => {
    if (g.w !== null) return null;
    const n = g.p.length, on = z => { z.t = (z.t + 1) % n; z.x = 0; z.d = 0; return z; };
    if (v === 'roll') {
      if (g.d) return null; const d = 1 + Math.floor(rnd() * 6), z = { ...g, m: g.m + 1, d, x: d === 6 ? g.x + 1 : g.x, l: null, r: [g.t, d, 0] };
      if (z.x === 3) { z.r[2] = 2; return on(z); }
      if (!goes(z, d).length) { z.r[2] = 1; if (d === 6) { z.d = 0; return z; } return on(z); }
      return z;
    }
    if (!g.d || !goes(g, g.d).includes(v)) return null;
    const z = { ...g, m: g.m + 1, p: g.p.map(p => p.slice()), d: 0 }, a = z.p[g.t][v], to = a < 0 ? 0 : a + g.d; z.p[g.t][v] = to; z.l = [g.t, v, a, to, -1, -1];
    const at = spot(n, g.t, to); let again = g.d === 6 || to === 56;
    if (at >= 0 && !SAFE.includes(at)) for (let s = 0; s < n; s++) if (s !== g.t) z.p[s].forEach((p, i) => { if (p >= 0 && spot(n, s, p) === at) { z.p[s][i] = -1; z.l[4] = s; z.l[5] = i; again = true; } });
    if (z.p[g.t].every(p => p === 56)) { z.w = g.t; return z; }
    return again ? z : on(z);
  },
  auto: g => { if (!g.d) return null; const l = goes(g, g.d), u = new Set(l.map(i => g.p[g.t][i])); return u.size === 1 ? l[0] : null; },
  fx: (a, z) => z.w !== null ? 'win' : z.m === a.m + 1 && !a.d ? 'dice' : z.l && z.l[4] >= 0 ? 'jump' : z.l && z.l[3] === 56 ? 'crown' : 'place',
  why: () => 'Everyone home',
  say: (g, N) => { if (g.l) { const [w, , , to, c] = g.l; if (c >= 0) return `${N[w]} sent ${N[c] === 'You' ? 'you' : N[c]} back`; if (to === 56) return `${N[w]} got one home`; } if (g.r && g.r[2]) return g.r[2] === 2 ? `${N[g.r[0]]} rolled three sixes and ${N[g.r[0]] === 'You' ? 'lose' : 'loses'} the go` : `${N[g.r[0]]} rolled ${g.r[1]} and can’t move`; return ''; },
  prompt: g => g.d ? 'Pick a counter to move' : 'Roll the dice',
  bot: (g, lv, o, rnd) => {
    if (!g.d) return 'roll'; const l = goes(g, g.d), n = g.p.length; if (lv === 'easy') return A.pick(l, rnd);
    const danger = p => { const at = spot(n, g.t, p); if (at < 0 || SAFE.includes(at)) return 0; let k = 0; for (let s = 0; s < n; s++) if (s !== g.t) for (const q of g.p[s]) if (q >= 0 && q < 51) { const gap = (at - spot(n, s, q) + 52) % 52; if (gap > 0 && gap < 7) k++; } return k; };
    const v = i => { const a = g.p[g.t][i], to = a < 0 ? 0 : a + g.d, at = spot(n, g.t, to); let s = to / 8 + (a < 0 ? 14 : 0) + (to === 56 ? 22 : 0) + (to > 50 && a < 51 ? 9 : 0); if (at >= 0 && !SAFE.includes(at)) for (let q = 0; q < n; q++) if (q !== g.t) for (const p of g.p[q]) if (p >= 0 && spot(n, q, p) === at) s += 26 + p / 2; if (lv === 'hard') s += danger(a) * (4 + a / 8) - danger(to) * (4 + to / 8); return s + rnd() * (lv === 'hard' ? 0.1 : 6); };
    return l.map(i => [i, v(i)]).sort((a, z) => z[1] - a[1])[0][0];
  },
  board: () => ({ ring: RING, safe: SAFE, lanes: LANE.map(f => [0, 1, 2, 3, 4].map(f)), yards: YARD }),
  view: (g, v) => {
    const n = g.p.length, can = v.mine && g.d ? goes(g, g.d) : [], T = [], at = {};
    g.p.forEach((ps, s) => ps.forEach((p, i) => { const c = colour(n, s), e = xy(c, p, i), k = e.join(); (at[k] ||= []).push(T.length); T.push({ id: s * 4 + i, c, s, i, x: e[0], y: e[1], can: s === g.t && can.includes(i), k: 1 }); }));
    for (const l of Object.values(at)) if (l.length > 1) l.forEach((q, j) => { const a = j / l.length * 6.283; T[q].x += Math.cos(a) * 0.2; T[q].y += Math.sin(a) * 0.2; T[q].k = 0.76; });
    let path = null; if (g.l) { const [s, i, a, b] = g.l, c = colour(n, s); path = { id: s * 4 + i, p: [] }; for (let q = a < 0 ? 0 : a + 1; q <= b; q++) path.p.push(xy(c, q, i)); path.back = g.l[4] >= 0 ? g.l[4] * 4 + g.l[5] : -1; }
    return { T, path, die: g.d || (g.r ? g.r[1] : 0), roll: v.mine && !g.d, col: g.p.map((_, s) => colour(n, s)), home: g.p.map(p => p.filter(q => q === 56).length), tok: g.p[0].length };
  },
});
})();

'use strict';
/* Drop Four: drop discs down the columns, four in a row wins. */
(() => {
const line = (g, i) => { // the winning four through square i
  const { c, r, b } = g, p = b[i], x = i % c, y = (i / c) | 0;
  for (const [dx, dy] of [[1, 0], [0, 1], [1, 1], [1, -1]]) {
    const l = [i];
    for (const s of [1, -1]) for (let k = 1; k < 8; k++) { const a = x + dx * k * s, d = y + dy * k * s; if (a < 0 || d < 0 || a >= c || d >= r || b[d * c + a] !== p) break; l.push(d * c + a); }
    if (l.length > 3) return l;
  }
  return null;
};
const foot = (g, x) => { for (let y = g.r - 1; y >= 0; y--) if (!g.b[y * g.c + x]) return y * g.c + x; return -1; };
const lines = {}; // every possible four on a board size
const all = (c, r) => lines[c] ||= (() => { const o = []; for (let y = 0; y < r; y++) for (let x = 0; x < c; x++) for (const [dx, dy] of [[1, 0], [0, 1], [1, 1], [1, -1]]) { const ex = x + dx * 3, ey = y + dy * 3; if (ex < c && ey < r && ey >= 0) o.push([0, 1, 2, 3].map(k => (y + dy * k) * c + x + dx * k)); } return o; })();
const judge = (g, me) => { let v = 0; for (const l of all(g.c, g.r)) { let a = 0, z = 0; for (const i of l) { const p = g.b[i]; if (p === me) a++; else if (p) z++; } if (a && !z) v += a === 3 ? 30 : a === 2 ? 5 : 1; else if (z && !a) v -= z === 3 ? 30 : z === 2 ? 5 : 1; } return v; };
const rank = (g0, secs, max) => {
  const g = { c: g0.c, r: g0.r, b: g0.b.slice() }, end = A.now() + secs * 1000, mid = (g.c - 1) / 2; let nodes = 0, late = false, left = g.b.filter(v => !v).length;
  const cols = [...Array(g.c).keys()].sort((a, z) => Math.abs(a - mid) - Math.abs(z - mid));
  const look = (d, a, z, me, ply) => {
    if ((++nodes & 127) === 0 && A.now() > end) late = true;
    if (late) return 0; if (!left) return 0; if (d <= 0) return judge(g, me);
    for (const x of cols) { const i = foot(g, x); if (i < 0) continue; g.b[i] = me; const w = line(g, i); g.b[i] = 0; if (w) return 10000 - ply; }
    let best = -1e6;
    for (const x of cols) { const i = foot(g, x); if (i < 0) continue; g.b[i] = me; left--; const v = -look(d - 1, -z, -a, 3 - me, ply + 1); g.b[i] = 0; left++; if (late) return 0; if (v > best) best = v; if (v > a) a = v; if (a >= z) break; }
    return best;
  };
  let done = cols.filter(x => foot(g, x) >= 0).map(x => [x, 0]); const me = g0.t + 1;
  for (let d = 1; d <= max; d++) {
    const l = []; let a = -1e6;
    for (const [x] of done) { const i = foot(g, x); g.b[i] = me; const w = line(g, i); left--; const v = w ? 10000 : -look(d - 1, -1e6, a === -1e6 ? 1e6 : -(a - 1), 3 - me, 1); g.b[i] = 0; left++; if (late) break; l.push([x, v]); if (v > a) a = v; }
    if (late) break; done = l.sort((p, q) => q[1] - p[1]); if (Math.abs(done[0][1]) > 9000) break;
  }
  return done;
};
A.add('four', {
  title: 'Drop Four', note: 'Line up four discs', icon: 'four', seats: [2, 2], invite: 'Play me at Drop Four.', levels: ['easy', 'medium', 'hard', 'expert'], undo: true,
  colours: ['Purple', 'Blue'],
  opts: [{ k: 'size', t: 'Board', v: [[7, '7 by 6'], [8, '8 by 7'], [9, '9 by 7']], d: 7 }, A.BEST, A.TIMER],
  help: [['The aim', 'Get four of your discs in a row: across, down or diagonally.'], ['Playing', 'Tap a column and your disc drops to the lowest free space.'], ['Draws', 'If the board fills up with no four in a row, it’s a draw.']],
  fresh: (o, n, st) => { const c = o.size, r = c === 7 ? 6 : 7; return { c, r, b: new Array(c * r).fill(0), t: st, m: 0, w: null, l: -1, line: null }; },
  ok: g => A.sane(g, 2) && A.int(g.c, 7, 9) && g.r === (g.c === 7 ? 6 : 7) && A.ints(g.b, g.c * g.r, 0, 2) && A.int(g.l, -1, 62) && (g.line === null || A.ints(g.line, -14, 0, 62)),
  moves: g => g.w !== null ? [] : [...Array(g.c).keys()].filter(x => !g.b[x]),
  play: (g, x) => {
    if (g.w !== null || !A.int(x, 0, g.c - 1)) return null;
    const i = foot(g, x); if (i < 0) return null;
    const z = { ...g, b: g.b.slice(), t: 1 - g.t, m: g.m + 1, l: i }; z.b[i] = g.t + 1; z.line = line(z, i);
    if (z.line) z.w = g.t; else if (z.b.every(v => v)) z.w = -1;
    return z;
  },
  bare: g => ({ ...g, l: -1 }),
  fx: (a, z) => z.line ? 'win' : 'place',
  why: g => g.w === -1 ? 'The board is full' : '',
  bot: (g, lv, o, rnd) => {
    if (lv === 'easy') { if (rnd() < 0.35) return A.pick(A.rules.four.moves(g), rnd); return rank(g, 0.2, 1)[0][0]; }
    if (lv === 'medium') { if (rnd() < 0.08) return A.pick(A.rules.four.moves(g), rnd); return rank(g, 0.4, 3)[0][0]; }
    return rank(g, lv === 'hard' ? 0.7 : 1.6, lv === 'hard' ? 5 : 42)[0][0];
  },
  view: (g, v) => ({ c: g.c, r: g.r, b: g.b, l: g.l, line: g.line || [], can: v.mine ? A.rules.four.moves(g) : [] }),
});
})();

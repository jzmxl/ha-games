'use strict';
/* Snakes and ladders on a hundred squares. 0 is off the board. */
(() => {
const LINKS = { 3: 22, 8: 30, 19: 41, 28: 77, 36: 55, 50: 69, 71: 92, 80: 99, 17: 5, 39: 20, 54: 34, 62: 24, 66: 45, 87: 49, 93: 73, 96: 75, 98: 58 };
const xy = p => { if (!p) return [-0.55, 9.5]; const r = (p - 1) / 10 | 0, i = (p - 1) % 10; return [(r % 2 ? 9 - i : i) + 0.5, 9.5 - r]; };
A.add('snakes', {
  title: 'Snakes and Ladders', note: 'Up the ladders, dodge the snakes', icon: 'snakes', seats: [2, 6], invite: 'Play me at Snakes and Ladders.', levels: [], dice: true,
  opts: [{ k: 'six', t: 'Roll again on a six', n: 'A six gives you another go', d: true }, { k: 'exact', t: 'Land exactly on 100', n: 'Roll too many and you bounce back', d: true }, A.BEST],
  help: [['The aim', 'Be the first to reach square 100.'], ['Your go', 'Tap the dice and your counter moves along by itself.'], ['Ladders and snakes', 'Land at the bottom of a ladder and you climb it. Land on a snake’s head and you slide down to its tail.']],
  fresh: (o, n, st) => ({ p: new Array(n).fill(0), t: st % n, m: 0, w: null, l: null }),
  ok: (g, n) => A.sane(g, n) && A.ints(g.p, n, 0, 100) && (g.l === null || A.ints(g.l, 5, 0, 100)),
  moves: g => g.w !== null ? [] : ['roll'],
  /* l: who, dice, from, landed on, ended on */
  play: (g, v, { rnd, o }) => {
    if (g.w !== null || v !== 'roll') return null;
    const d = 1 + Math.floor(rnd() * 6), a = g.p[g.t], z = { ...g, p: g.p.slice(), m: g.m + 1 }; let b = a + d; if (b > 100) b = o.exact ? 200 - b : 100;
    const e = LINKS[b] || b; z.p[g.t] = e; z.l = [g.t, d, a, b, e]; if (e === 100) z.w = g.t; else if (!(o.six && d === 6)) z.t = (g.t + 1) % g.p.length;
    return z;
  },
  fx: (a, z) => z.w !== null ? 'win' : z.l[4] > z.l[3] ? 'crown' : z.l[4] < z.l[3] ? 'lose' : 'dice',
  why: () => 'Reached 100 first',
  say: (g, N) => { if (!g.l) return ''; const [w, d, , b, e] = g.l, n = N[w]; return `${n} rolled ${d}` + (e > b ? ` and climbed to ${e}` : e < b ? ` and slid down to ${e}` : ''); },
  prompt: () => 'Roll the dice',
  bot: () => 'roll',
  board: () => ({ links: Object.entries(LINKS).map(([a, b]) => [+a, b, xy(+a), xy(b)]) }),
  view: (g, v) => {
    const at = {}, T = g.p.map((p, s) => { const [x, y] = xy(p); (at[p] ||= []).push(s); return { id: s, c: s, x, y, k: 1, n: p }; });
    for (const [p, l] of Object.entries(at)) if (l.length > 1) l.forEach((s, j) => { if (+p) { const a = j / l.length * 6.283; T[s].x += Math.cos(a) * 0.22; T[s].y += Math.sin(a) * 0.22; T[s].k = 0.72; } else T[s].y -= j * 0.75; });
    let path = null; if (g.l) { const [s, d, a, b, e] = g.l, p = []; for (let i = 1; i <= d; i++) p.push(xy(a + i > 100 ? (v.o.exact ? 200 - a - i : 100) : a + i)); if (e !== b) p.push(xy(e)); path = { id: s, p, slide: e !== b, back: -1 }; }
    return { T, path, die: g.l ? g.l[1] : 0, roll: v.mine };
  },
});
})();

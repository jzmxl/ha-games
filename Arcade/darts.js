'use strict';
/* Darts. A throw is where it lands: tenths of a millimetre from the bull, y pointing down. */
(() => {
const NUM = [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5];
const RAD = [63.5, 159, 990, 1070, 1620, 1700]; // bull, outer bull, treble, double
const score = (x, y) => { // [points, times, number]
  const r = Math.sqrt(x * x + y * y); if (r <= RAD[0]) return [50, 2, 25]; if (r <= RAD[1]) return [25, 1, 25]; if (r > RAD[5]) return [0, 0, 0];
  const n = NUM[Math.floor((Math.atan2(x, -y) * 180 / Math.PI + 369) / 18) % 20], k = r >= RAD[4] ? 2 : r >= RAD[2] && r <= RAD[3] ? 3 : 1; return [n * k, k, n];
};
const spot = (n, k) => { if (n === 25) return k === 2 ? [0, 0] : [0, 110]; const a = NUM.indexOf(n) * Math.PI / 10, r = k === 3 ? 1030 : k === 2 ? 1660 : 1350; return [Math.round(Math.sin(a) * r), Math.round(-Math.cos(a) * r)]; };
const word = ([p, k, n]) => !k ? 'Miss' : n === 25 ? (k === 2 ? 'Bull' : 'Outer bull') : (k === 3 ? 'Treble ' : k === 2 ? 'Double ' : '') + n;
const plan = (left, darts, dbl) => { // what to aim at
  const D = n => [n, 2]; if (!dbl) { if (left <= 20) return [left, 1]; if (left === 50) return [25, 2]; for (let n = 20; n > 0; n--) if (n * 3 === left) return [n, 3]; for (let n = 20; n > 0; n--) if (n * 2 === left) return [n, 2]; return left > 60 ? [20, 3] : [Math.min(20, left - 1), 1]; }
  if (left <= 40 && left % 2 === 0) return D(left / 2); if (left === 50 && darts === 1) return [25, 2];
  if (left < 41) return [left > 33 ? left - 32 : left > 17 ? left - 16 : left > 9 ? left - 8 : left > 5 ? left - 4 : left - 2 || 1, 1];
  if (left <= 60) return [left - 40 > 0 && left - 40 <= 20 ? left - 40 : 20, 1];
  if (darts > 1) for (const n of [20, 19, 18, 17, 16, 15, 14, 13, 12, 11, 10, 9, 8, 7]) { const r = left - n * 3; if (r === 40 || r === 32 || r === 36 || r === 24 || r === 16 || r === 50 && darts > 1) return [n, 3]; }
  return left > 100 || left > 62 ? [left % 2 && left < 80 ? 19 : 20, 3] : [20, 1];
};
A.add('darts', {
  title: 'Darts', note: '501 or round the clock', icon: 'darts', seats: [2, 4], solo: true, invite: 'Play me at darts.', levels: ['easy', 'medium', 'hard', 'expert'],
  opts: [{ k: 'from', t: 'Game', v: [[101, '101'], [301, '301'], [501, '501'], [1, 'Clock']], d: 301 }, A.BEST, { k: 'dbl', t: 'Finish on a double', n: 'Your last dart has to hit a double or the bull', d: true }, { k: 'sway', t: 'Steady hand', n: 'Less sway while you aim', d: false }],
  help: [['Throwing', 'Touch the board and drag to aim. The sight sways, so wait for it to cross your target, then lift your finger to throw.'], ['301, 501 and 101', 'Your score counts down from the start. The first to reach exactly zero wins. You get three darts a go.'], ['Finishing on a double', 'With this on, your last dart has to land in the thin outer ring or the bull.'], ['Going bust', 'Score too many, or leave one with doubles on, and that go doesn’t count.'], ['Clock', 'Hit 1, then 2, and so on up to 20, then either bull. Doubles and trebles count as the number.']],
  fresh: (o, n, st) => ({ left: new Array(n).fill(o.from === 1 ? 1 : o.from), t: st % n, d: [], s: o.from === 1 ? 1 : o.from, m: 0, w: null, l: null, thr: new Array(n).fill(0), top: new Array(n).fill(0) }),
  ok: (g, n) => A.sane(g, n) && A.ints(g.left, n, 0, 501) && Array.isArray(g.d) && g.d.length < 4 && g.d.every(d => A.ints(d, 2, -4000, 4000)) && A.int(g.s, 0, 501) && A.ints(g.thr, n, 0, 9999) && A.ints(g.top, n, 0, 180) && (g.l === null || (A.int(g.l.who, 0, n - 1) && Array.isArray(g.l.d) && g.l.d.length < 4 && g.l.d.every(d => A.ints(d, 2, -4000, 4000)) && A.int(g.l.sum, 0, 180) && A.int(g.l.bust, 0, 1))),
  moves: () => [],
  /* l: the last finished go */
  play: (g, v, { o }) => {
    if (g.w !== null || !A.ints(v, 2, -4000, 4000)) return null;
    const z = { ...g, left: g.left.slice(), d: [...g.d, v], m: g.m + 1, thr: g.thr.slice(), top: g.top.slice() }, [p, k, n] = score(...v); z.thr[g.t]++; let bust = false;
    if (o.from === 1) { if (n && n === (z.left[g.t] === 21 ? 25 : z.left[g.t])) { if (z.left[g.t] === 21) z.w = g.t; else z.left[g.t]++; } } else { const r = z.left[g.t] - p; if (r === 0 && (k === 2 || !o.dbl)) { z.left[g.t] = 0; z.w = g.t; } else if (r < (o.dbl ? 2 : 1)) bust = true; else z.left[g.t] = r; }
    if (bust) z.left[g.t] = g.s;
    if (z.w !== null || bust || z.d.length === 3) { const sum = o.from === 1 || bust ? 0 : z.d.reduce((a, d) => a + score(...d)[0], 0); z.top[g.t] = Math.max(z.top[g.t], sum); z.l = { who: g.t, d: z.d, sum, bust: bust ? 1 : 0 }; if (z.w === null) { z.t = (g.t + 1) % g.left.length; z.d = []; z.s = z.left[z.t]; } }
    return z;
  },
  fx: (a, z) => { if (z.w !== null) return 'win'; if (z.l && z.l !== a.l && z.l.bust) return 'bad'; const d = z.d.length ? z.d[z.d.length - 1] : z.l.d[z.l.d.length - 1], s = score(...d); return s[1] === 3 || s[2] === 25 ? 'crown' : 'dart'; },
  why: () => '',
  say: (g, N) => { if (g.d.length) return g.d.map(d => word(score(...d))).join(', '); const l = g.l; if (!l) return ''; return `${N[l.who]} ${l.bust ? 'went bust' : l.sum ? 'scored ' + l.sum : 'threw ' + l.d.map(d => word(score(...d))).join(', ')}`; },
  prompt: (g, o) => o.from === 1 ? 'Aim for ' + (g.left[g.t] === 21 ? 'the bull' : g.left[g.t]) : A.s(3 - g.d.length, 'dart') + ' left',
  bot: (g, lv, o, rnd) => {
    const dev = { easy: 520, medium: 260, hard: 130, expert: 62 }[lv], [n, k] = o.from === 1 ? [g.left[g.t] === 21 ? 25 : g.left[g.t], 1] : plan(g.left[g.t], 3 - g.d.length, o.dbl), [x, y] = spot(n, k), e = () => Math.sqrt(-2 * Math.log(1 - rnd() * 0.999)) * Math.cos(6.2832 * rnd()) * dev, c = v => Math.max(-3900, Math.min(3900, Math.round(v)));
    return [c(x + e()), c(y + e())];
  },
  score, spot, word, plan,
  board: () => ({ num: NUM, rad: RAD }),
  view: (g, v) => {
    const on = g.d.length || !g.l ? { who: g.t, d: g.d } : g.l, clock = v.o.from === 1, aim = v.mine && !clock && g.left[g.t] <= 170 ? plan(g.left[g.t], 3 - g.d.length, v.o.dbl) : null;
    return { left: g.left, clock, darts: on.d.map(d => ({ x: d[0], y: d[1], s: word(score(...d)) })), who: on.who, thrown: g.d.length, top: g.top, hint: aim ? 'Try ' + word([1, aim[1], aim[0]]).toLowerCase() : '', aim: v.mine && clock ? [g.left[g.t] === 21 ? 25 : g.left[g.t], 1] : aim, sway: v.o.sway ? 0.45 : 1 };
  },
});
})();

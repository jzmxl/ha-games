'use strict';
/* Sea Battle. A fleet is a list of [first square, 1 if it runs down] in the order of the ship sizes. */
(() => {
const FLEETS = { 0: [5, 4, 3, 3, 2], 1: [4, 3, 3, 2, 2, 2, 1, 1, 1, 1] }, sizes = o => FLEETS[o.fleet];
const NAMES = { 5: 'carrier', 4: 'battleship', 3: 'cruiser', 2: 'destroyer', 1: 'patrol boat' };
const cells = ([p, d], n) => { const x = p % 10, y = p / 10 | 0; if (d ? y + n > 10 : x + n > 10) return null; return Array.from({ length: n }, (_, i) => p + i * (d ? 10 : 1)); };
const round = (p, f) => { const x = p % 10, y = p / 10 | 0; for (let a = -1; a < 2; a++) for (let b = -1; b < 2; b++) if (x + a >= 0 && x + a < 10 && y + b >= 0 && y + b < 10) f((y + b) * 10 + x + a); };
const good = (f, o) => { // every ship on the board, not overlapping, and not touching if that's the rule
  const S = sizes(o); if (!Array.isArray(f) || f.length !== S.length) return false; const used = new Set();
  for (let i = 0; i < S.length; i++) { if (!A.ints(f[i], 2, 0, 99) || f[i][1] > 1) return false; const c = cells(f[i], S[i]); if (!c || c.some(p => used.has(p))) return false; for (const p of c) { if (o.gap) round(p, q => used.add(q)); } for (const p of c) used.add(p); }
  return true;
};
/* With the gap rule the check above marks a ship's own surround, so ships are placed in order against what came before. */
const deal = (o, rnd) => { const S = sizes(o); for (;;) { const f = []; const used = new Set(); let ok = true; for (const n of S) { let tries = 0, c, s; do { s = [Math.floor(rnd() * 100), rnd() < 0.5 ? 1 : 0]; c = cells(s, n); } while ((!c || c.some(p => used.has(p))) && ++tries < 200); if (tries >= 200) { ok = false; break; } f.push(s); for (const p of c) { used.add(p); if (o.gap) round(p, q => used.add(q)); } } if (ok) return f; } };
const sunk = (g, side, o) => g.f[side].map((s, i) => cells(s, sizes(o)[i]).every(p => g.s[side][p] === '2')); // is each ship gone
const mark = (s, p, v) => s.slice(0, p) + v + s.slice(p + 1);
A.add('sea', {
  title: 'Sea Battle', note: 'Find and sink their fleet', icon: 'sea', seats: [2, 2], hidden: true, invite: 'Play me at Sea Battle.', levels: ['easy', 'medium', 'hard'],
  opts: [{ k: 'fleet', t: 'Fleet', v: [[0, '5 big ships'], [1, '10 small ships']], d: 0 }, A.BEST, A.TIMER, { k: 'again', t: 'Hit and shoot again', n: 'Keep going until you miss', d: true }, { k: 'gap', t: 'Ships can’t touch', n: 'Leave a square between them', d: true }],
  help: [['Setting up', 'Drag your ships into place and tap one to turn it, or shuffle until you like it.'], ['Shooting', 'Tap a square on their sea. Orange is a hit and a dot is a miss.'], ['Sinking', 'Hit every square of a ship to sink it. Sink the whole fleet to win.'], ['Ships that can’t touch', 'With this on, the squares round a sunk ship are cleared for you, because nothing can be there.']],
  /* s: what has happened to each side's sea. 0 nothing, 1 miss, 2 hit */
  fresh: (o, n, st) => ({ f: [null, null], s: ['0'.repeat(100), '0'.repeat(100)], t: st, m: 0, w: null, l: null }),
  ok: (g, n, o) => A.sane(g, 2) && Array.isArray(g.f) && g.f.length === 2 && g.f.every(f => f === null || good(f, o)) && Array.isArray(g.s) && g.s.length === 2 && g.s.every(s => typeof s === 'string' && /^[0-2]{100}$/.test(s)) && (g.l === null || A.ints(g.l, 4, -1, 99)),
  open: (g, seat) => g.w === null && g.f[seat] === null, // both sides set up at the same time
  moves: g => g.w !== null || !g.f[0] || !g.f[1] ? [] : [...g.s[1 - g.t]].map((v, i) => (v === '0' ? i : -1)).filter(i => i >= 0),
  /* l: who shot, where, 1 miss or 2 hit, size of the ship sunk */
  play: (g, v, { o, seat }) => {
    if (g.w !== null) return null;
    if (v && v.fleet) { if (seat === undefined || g.f[seat] || !good(v.fleet, o)) return null; const f = g.f.slice(); f[seat] = v.fleet.map(s => [s[0], s[1]]); return { ...g, f, m: g.m + 1 }; }
    if (!g.f[0] || !g.f[1] || !A.int(v, 0, 99)) return null;
    const him = 1 - g.t; if (g.s[him][v] !== '0') return null;
    const S = sizes(o), k = g.f[him].findIndex((s, i) => cells(s, S[i]).includes(v)), z = { ...g, s: g.s.slice(), m: g.m + 1 }; z.s[him] = mark(z.s[him], v, k < 0 ? '1' : '2'); z.l = [g.t, v, k < 0 ? 1 : 2, 0];
    if (k >= 0) { const c = cells(g.f[him][k], S[k]); if (c.every(p => z.s[him][p] === '2')) { z.l[3] = S[k]; if (o.gap) for (const p of c) round(p, q => { if (z.s[him][q] === '0') z.s[him] = mark(z.s[him], q, '1'); }); if (sunk(z, him, o).every(x => x)) z.w = g.t; } }
    if (z.w === null && !(k >= 0 && o.again)) z.t = him;
    return z;
  },
  fx: (a, z) => z.w !== null ? 'win' : !z.l || (a.l && a.m + 1 !== z.m) ? 'place' : z.l[3] ? 'boom' : z.l[2] === 2 ? 'jump' : 'splash',
  why: () => 'The whole fleet is sunk',
  say: (g, N) => { if (!g.l) return ''; const [w, , r, k] = g.l, n = N[w]; return k ? `${n} sank a ${NAMES[k]}` : `${n} ${r === 2 ? 'hit' : 'missed'}`; },
  prompt: g => !g.f[0] || !g.f[1] ? '' : 'Pick a square to shoot',
  first: (g, seat, o, rnd) => ({ fleet: deal(o, rnd) }), // what a bot does while it's setting up
  bot: (g, lv, o, rnd) => {
    const him = 1 - g.t, s = g.s[him], free = A.rules.sea.moves(g), S = sizes(o), dead = sunk(g, him, o), gone = new Set(g.f[him].flatMap((f, i) => (dead[i] ? cells(f, S[i]) : []))), live = [...s].map((v, i) => (v === '2' && !gone.has(i) ? i : -1)).filter(i => i >= 0);
    if (lv === 'easy' && (rnd() < 0.4 || !live.length)) return A.pick(free, rnd);
    const left = S.filter((_, i) => !dead[i]), w = new Array(100).fill(0); // how many ways a ship could cover each square
    for (const n of left) for (let p = 0; p < 100; p++) for (const d of n > 1 ? [0, 1] : [0]) { const c = cells([p, d], n); if (!c || c.some(q => s[q] === '1' || gone.has(q))) continue; const hits = c.filter(q => s[q] === '2').length; if (live.length && !hits) continue; for (const q of c) if (s[q] === '0') w[q] += hits ? 40 ** Math.min(hits, 3) : 1; }
    if (lv !== 'hard' && !live.length) return A.pick(free, rnd);
    const top = Math.max(...free.map(p => w[p])), l = free.filter(p => w[p] === top); return A.pick(l, rnd);
  },
  deal, good, cells, sizes,
  view: (g, v) => {
    const me = v.side, him = 1 - me, S = sizes(v.o), ship = (side, all) => g.f[side] ? g.f[side].map((f, i) => ({ p: f[0], d: f[1], n: S[i], dead: sunk(g, side, v.o)[i] })).filter(x => all || x.dead) : [];
    const count = side => g.f[side] ? sunk(g, side, v.o).filter(x => !x).length : S.length;
    return { set: !g.f[me] && !v.watching, wait: !!g.f[me] && !g.f[him], S, mine: g.s[me], his: g.s[him], ships: ship(me, !v.watching), hisShips: ship(him, g.w !== null), left: [count(me), count(him)], can: v.mine && !!g.f[0] && !!g.f[1], l: g.l };
  },
});
})();

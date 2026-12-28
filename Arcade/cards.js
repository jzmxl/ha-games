'use strict';
/* Last Card: match the colour or the number, first to empty their hand wins.
   A card is a number: colour * 13 + face for the four colours (0-9, 10 skip, 11 turn round, 12 take two), 52 wild, 53 wild take four. */
(() => {
const NAMES = ['purple', 'blue', 'green', 'yellow'], FACES = ['Skip', 'Turn round', 'Take two'];
const col = c => c < 52 ? (c / 13) | 0 : -1, face = c => c < 52 ? c % 13 : c;
const deck = () => { const d = []; for (let c = 0; c < 4; c++) for (let f = 0; f < 13; f++) { d.push(c * 13 + f); if (f) d.push(c * 13 + f); } for (let i = 0; i < 4; i++) d.push(52, 53); return d; };
const fits = (g, c) => g.pen ? (face(c) === face(g.p[g.p.length - 1])) : c >= 52 || col(c) === g.c || face(c) === face(g.p[g.p.length - 1]);
const take = (g, who, n, rnd) => { // changes g
  let got = 0;
  for (; got < n; got++) {
    if (!g.d.length) { const top = g.p.pop(); g.d = A.shuffle(g.p, rnd); g.p = [top]; if (!g.d.length) break; }
    g.h[who].push(g.d.pop());
  }
  return got;
};
const step = (g, n) => ((g.t + g.dir * n) % g.h.length + g.h.length * 2) % g.h.length;
const best = h => { const n = [0, 0, 0, 0]; for (const c of h) if (c < 52) n[col(c)]++; return n.indexOf(Math.max(...n)); };
/* A sensible card to play, going by your own hand and how many cards the next player has. */
const sense = (g, plays, rnd) => {
  const h = g.h[g.t], next = g.h[step(g, 1)].length, want = best(h); let top = -99, pick = plays[0];
  for (const m of plays) {
    const c = h[m[1]], f = face(c), k = c < 52 ? col(c) : m[2]; let v = rnd() * 3; for (const x of h) if (x < 52 && col(x) === k) v++;
    if (c >= 52) v += m[2] === want ? 1 : -6; if (f >= 10 && f <= 12) v += next < 3 ? 9 : 2; if (c === 53) v += next < 3 ? 14 : -5; else if (c === 52) v -= 4;
    if (v > top) { top = v; pick = m; }
  }
  return pick;
};
A.add('cards', {
  title: 'Last Card', note: 'Match, skip and stack', icon: 'cards', seats: [2, 6], hidden: true, invite: 'Play me at Last Card.', levels: ['easy', 'medium'],
  opts: [{ k: 'deal', t: 'Cards each', v: [[5, '5'], [7, '7'], [10, '10']], d: 7 }, A.BEST, A.TIMER, { k: 'stack', t: 'Stacking', n: 'Answer a take two with another and pass it on', d: false }, { k: 'call', t: 'Call your last card', n: 'Forget to call it and you pick up two', d: true }],
  help: [['The aim', 'Be the first to get rid of all your cards.'], ['Your go', 'Play a card that matches the colour or the number of the top card. If you can’t, take one. If that one fits, you can play it straight away.'], ['Special cards', 'Skip misses out the next player. Turn round changes direction, and works like a skip with two players. Take two makes the next player pick up two and miss their go.'], ['Wild cards', 'Play one at any time and choose the colour. The take four one makes the next player pick up four and miss their go.'], ['Last card', 'When you’re about to play your second-to-last card, tap “Last card!” first. Forget and you pick up two.'], ['Stacking', 'With this on, you can answer a take two with your own take two, and the next player gets the lot. It works for take fours too.']],
  fresh: (o, n, st, rnd) => {
    const g = { d: A.shuffle(deck(), rnd), h: [], p: [], c: 0, dir: 1, t: st % n, pen: 0, dr: 0, m: 0, w: null, l: null };
    for (let i = 0; i < n; i++) g.h.push(g.d.splice(-o.deal));
    const i = g.d.findIndex(c => c < 52 && face(c) < 10); g.p = g.d.splice(i, 1); g.c = col(g.p[0]);
    return g;
  },
  ok: (g, n) => A.sane(g, n) && Array.isArray(g.h) && g.h.length === n && g.h.every(h => A.ints(h, -108, 0, 53)) && A.ints(g.d, -108, 0, 53) && A.ints(g.p, -108, 0, 53) && g.p.length > 0 && A.int(g.c, 0, 3) && (g.dir === 1 || g.dir === -1) && A.int(g.pen, 0, 60) && A.int(g.dr, 0, 1) && (g.l === null || (A.ints(g.l, -6, -1, 108) && g.l.length === 6)),
  /* [0, card index, colour, called] plays, [1] takes, [2] keeps the card just taken */
  moves: g => {
    if (g.w !== null) return []; const h = g.h[g.t], out = [];
    h.forEach((c, i) => { if (g.dr && i !== h.length - 1) return; if (fits(g, c)) { if (c < 52) out.push([0, i, 0, 1]); else for (let k = 0; k < 4; k++) out.push([0, i, k, 1]); } });
    out.push(g.dr ? [2] : [1]); return out;
  },
  /* l: who, what they did (0 played, 1 took, 2 kept), card, who picked up, how many, forgot to call */
  play: (g, v, x) => {
    if (g.w !== null || !Array.isArray(v)) return null;
    const z = { ...g, h: g.h.map(h => h.slice()), d: g.d.slice(), p: g.p.slice(), m: g.m + 1, dr: 0 }, h = z.h[g.t], { rnd, o } = x;
    if (v[0] === 2) { if (!g.dr) return null; z.t = step(g, 1); z.l = [g.t, 2, -1, -1, 0, 0]; return z; }
    if (v[0] === 1) {
      if (g.dr) return null;
      if (g.pen) { const n = take(z, g.t, g.pen, rnd); z.pen = 0; z.t = step(g, 1); z.l = [g.t, 1, -1, g.t, n, 0]; return z; }
      const n = take(z, g.t, 1, rnd); z.l = [g.t, 1, -1, g.t, n, 0];
      if (n && fits(z, h[h.length - 1])) z.dr = 1; else z.t = step(g, 1);
      return z;
    }
    const c = h[v[1]]; if (v[0] !== 0 || c === undefined || !fits(g, c) || (g.dr && v[1] !== h.length - 1) || (c >= 52 && !A.int(v[2], 0, 3))) return null;
    h.splice(v[1], 1); z.p.push(c); z.c = c < 52 ? col(c) : v[2]; z.l = [g.t, 0, c, -1, 0, 0];
    if (!h.length) { z.w = g.t; z.pen = 0; return z; }
    if (o.call && h.length === 1 && !v[3]) { z.l[5] = 1; z.l[3] = g.t; z.l[4] = take(z, g.t, 2, rnd); }
    const f = face(c), two = z.h.length === 2; let go = 1;
    if (f === 10 || (f === 11 && two)) go = 2; else if (f === 11) z.dir = -g.dir;
    const n = f === 12 ? 2 : f === 53 ? 4 : 0;
    if (n) {
      const to = step(z, 1);
      if (o.stack) z.pen = g.pen + n; else { if (z.l[3] < 0) z.l[3] = to; const k = take(z, to, n, rnd); if (z.l[3] === to) z.l[4] = k; go = 2; }
    }
    z.t = step(z, go); return z;
  },
  fx: (a, z) => z.w !== null ? 'win' : z.l[1] === 0 ? (face(z.l[2]) > 9 ? 'jump' : 'card') : 'tick',
  why: () => '',
  say: (g, N) => {
    if (!g.l) return ''; const [who, did, c, to, n, forgot] = g.l, w = N[who];
    const card = c < 0 ? '' : c === 52 ? 'a wild and chose ' + NAMES[g.c] : c === 53 ? 'a wild take four and chose ' + NAMES[g.c] : NAMES[col(c)] + ' ' + (face(c) > 9 ? FACES[face(c) - 10].toLowerCase() : face(c));
    let t = did === 0 ? `${w} played ${card}` : did === 1 ? `${w} took ${A.s(n, 'card')}` : `${w} kept it`;
    if (forgot) t += '. Forgot to call it, so picks up ' + n; else if (did === 0 && to >= 0) t += `. ${N[to]} ${N[to] === 'You' ? 'pick' : 'picks'} up ${n}`;
    return t;
  },
  prompt: g => g.pen ? `Take ${g.pen}, or pass it on` : g.dr ? 'Play it, or keep it' : '',
  auto: g => { const l = A.rules.cards.moves(g); return g.pen && l.length === 1 ? l[0] : null; },
  bot: (g, lv, o, rnd) => {
    const l = A.rules.cards.moves(g), plays = l.filter(m => m[0] === 0), h = g.h[g.t]; if (!plays.length) return l[0];
    if (lv === 'easy') { const m = A.pick(plays, rnd); return [0, m[1], m[2], rnd() < 0.6 ? 1 : 0]; }
    return sense(g, plays, rnd);
  },
  view: (g, v) => {
    const me = v.side, h = g.h[me] || [], can = v.mine ? A.rules.cards.moves(g) : [], ok = new Set(can.filter(m => m[0] === 0).map(m => m[1])), card = (c, i) => ({ c: col(c), f: face(c), i, ok: ok.has(i), id: i });
    return { hand: h.map(card).sort((a, z) => (a.c < 0 ? 9 : a.c) - (z.c < 0 ? 9 : z.c) || a.f - z.f), top: card(g.p[g.p.length - 1], -1), c: g.c, dir: g.dir, left: g.h.map(x => x.length), deck: g.d.length, take: can.some(m => m[0] === 1), keep: can.some(m => m[0] === 2), pen: g.pen, call: v.o.call && v.mine && h.length === 2 && ok.size > 0, order: g.h.map((_, i) => (me + g.dir * i + g.h.length * 2) % g.h.length).slice(1) };
  },
});
})();

'use strict';
/* Shared by the browser pages and the iPhone app. No screens in here. */
globalThis.A = { rules: {}, order: [] };
A.int = (v, a, b) => Number.isInteger(v) && v >= a && v <= b;
/* An array of whole numbers in a range. n: exact length, or minus the longest allowed. */
A.ints = (x, n, a, b) => Array.isArray(x) && (n < 0 ? x.length <= -n : x.length === n) && x.every(v => A.int(v, a, b));
A.pick = (l, rnd) => l[Math.floor(rnd() * l.length)];
A.shuffle = (l, rnd) => { const a = l.slice(); for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(rnd() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };
A.now = () => Date.now();
A.add = (k, r) => { r.k = k; A.rules[k] = r; A.order.push(k); };
/* The options every game shares. */
A.BEST = { k: 'best', t: 'Match length', v: [[1, 'One game'], [3, 'First to 2'], [5, 'First to 3']], d: 1 };
A.TIMER = { k: 'timer', t: 'Time for each go', v: [[0, 'No limit'], [30, '30 sec'], [60, '60 sec']], d: 0 };
A.opts = (k, o) => { // fills in anything missing and drops anything odd
  const out = {};
  for (const x of A.rules[k].opts) { const v = o && o[x.k]; out[x.k] = x.v ? (x.v.some(p => p[0] === v) ? v : x.d) : (typeof v === 'boolean' ? v : x.d); }
  return out;
};
/* Things every game's state has: whose go, how many moves, who won (-1 is a draw) and why. */
A.sane = (g, n) => g && typeof g === 'object' && A.int(g.t, 0, n - 1) && A.int(g.m, 0, 9999) && (g.w === null || A.int(g.w, -1, n - 1)) && (g.why === undefined || (typeof g.why === 'string' && g.why.length < 12));
A.has = n => (n === 'You' ? 'You have' : n + ' has');
A.s = (n, w) => n + ' ' + w + (n === 1 ? '' : 's');

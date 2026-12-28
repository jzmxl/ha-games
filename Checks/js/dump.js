// Plays random games with the web engines and writes every position, its moves and what each move leads to.
const fs = require('fs'), dir = process.argv[2];
const C = require(dir + '/checkers/game/engine.js'), E = require(dir + '/noughts/game/engine.js');
let s = 7; const r = () => { s = (s * 1103515245 + 12345) % 2147483648; return s / 2147483648; };
const out = [], put = x => out.push(JSON.stringify(x));
for (let k = 0; k < 160; k++) {
  let g = C.fresh({ size: k % 3 ? 8 : 6, must: k % 4 !== 1, fly: k % 5 < 2 }, k % 2);
  while (g.w === null) { const l = C.moves(g).concat(C.canStop(g) ? ['stop'] : []), i = (r() * l.length) | 0; put({ k: 'c', g, l: l.map(m => m === 'stop' ? [-1, -1, -1] : m), i, z: C.play(g, l[i]) }); g = C.play(g, l[i]); }
}
const mv = m => m.t === 'put' ? [0, m.i, m.s || 0] : m.t === 'swap' ? [1, m.a, m.b] : m.t === 'block' ? [2, m.i, 0] : [3, 0, 0];
for (let k = 0; k < 900; k++) {
  let g = E.fresh(E.MODES[k % 6], k % 2, k % 4 > 1);
  while (g.w === null) { const l = [...E.puts(g), ...E.cardMoves(g)], i = (r() * l.length) | 0; put({ k: 'n', g, l: l.map(mv), i, z: E.play(g, l[i]) }); g = E.play(g, l[i]); }
}
const L = require(dir + '/noughts/game/levels.js');
for (const l of L) if (l.n) put({ k: 'p', m: l.m, n: l.n, s: l.seed, g: E.puzzle(l.m, l.n, l.seed).g });
for (let d = 20800; d < 20828; d++) { const [m, n] = [['vanish', 2], ['classic', 2], ['four', 2], ['big', 2], ['vanish', 3], ['four', 2], ['big', 3]][d % 7]; put({ k: 'p', m, n, s: d * 7919, g: E.puzzle(m, n, d * 7919).g }); }
fs.writeFileSync(process.argv[3], out.join('\n'));

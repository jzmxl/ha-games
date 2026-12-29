'use strict';
/* Lets the iPhone app ask what should be on a 3D table and how it moves. The app draws it. */
(() => {
const A = globalThis.A, J = JSON.stringify, all = {}; let n = 0, S = null;
const box = t => (typeof t.sc.box === 'function' ? t.sc.box(t.v || {}) : t.sc.box);
/* movement goes across as plain numbers, eight for each moment, which is far quicker than text */
const say = (t, list, d, x = {}) => { let N = 0, o = 0; for (const k of d.tracks) N += k.k.length; const K = A.T.keys = new Float32Array(N), tr = d.tracks.map(k => { K.set(k.k, o); const r = [k.id, o, k.k.length / 8]; o += k.k.length; return r; }), put = new Set(d.put); return J({ all: list.map(q => ({ i: q.id, m: q.m, t: q.t, p: q.p, r: q.r, s: q.s, w: q.w, n: put.has(q) ? 1 : 0 })), gone: d.gone.map(g => [g.id, g.d]), tr, ev: d.ev, d: d.d, box: box(t), up: t.sc.up, flat: !t.sc.upright, ...x }); };
A.T = {
  keys: new Float32Array(0), look: k => J(A.looks[k]), snap(s) { S = JSON.parse(s); },
  open(k) { all[++n] = { k, sc: A.scene[k](), D: new A.Director(), v: null }; return n; }, close(i) { delete all[i]; },
  /* v: what's on the table, or '' to use the game being played here. held: [id, x, y, z] for a thing in someone's hand */
  show(i, v, ui, fresh, calm, held) { const t = all[i], s = S || {}, u = JSON.parse(ui); t.v = v ? JSON.parse(v) : s.v; const h = held ? JSON.parse(held) : null; if (h) t.D.hold(h[0], h.slice(1)); const list = t.sc.make(t.v, s, u); return say(t, list, t.D.set(list, { fresh, calm })); },
  /* the last carrom shot, as movement */
  film(i) { const t = all[i], f = A.app.replay ? JSON.parse(A.app.replay()) : null; if (!f) return ''; const B = A.rules.carrom.board(), T = A.filmTracks(f), F = f.frames[0], start = []; t.v = S.v; for (let k = 0; k < 20; k++) if (F[k * 2] !== 9999) start.push({ id: 'k' + k, m: 'coin:' + (k === 19 ? B.sr : B.pr) / 100, t: k === 19 ? 'striker' : k === 0 ? 'red' : k < 10 ? 'pale' : 'dark', p: [F[k * 2] / 1000, 0.012, F[k * 2 + 1] / 1000] }); const list = [...t.sc.make({ ...S.v, p: [] }, S, {}), ...start], d = t.D.set(list, { fresh: true }); return say(t, list, { ...d, tracks: T.tracks, ev: T.ev, d: T.d }); },
};
})();

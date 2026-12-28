'use strict';
/* A match on one screen or at an online table, for any of the games. It has no screens and no
   network of its own: `host` supplies those, so the web page and the iPhone app run the same code.
   host: { changed(), fx(name, power), toast(text), after(ms, fn), think(k, g, level, o, done), store(key), keep(key, value),
           dial(path, code, fresh, { text, closed }) -> { send(text), close() } } */
(() => {
const CODES = 'BCDFGHJKLMNPQRSTVWXZ', uid = () => Math.random().toString(36).slice(2, 10).padEnd(8, '0');
const nice = s => String(s || '').trim().slice(0, 12) || 'Player';
A.nice = nice; A.freshCode = () => Array.from({ length: 4 }, () => CODES[Math.random() * CODES.length | 0]).join('');
A.cleanCode = s => { const t = String(s || '').toUpperCase().replace(/[^A-Z]/g, ''); return t.length === 4 ? t : null; };
const BOTS = ['Ada', 'Bruno', 'Cleo', 'Dex', 'Esme'], LEVEL = { easy: 'Easy', medium: 'Medium', hard: 'Hard', expert: 'Expert' };
A.LEVEL = LEVEL;
const PATIENCE = 60, COVER = 30; // seconds before someone who has gone loses, or a bot plays for them
const need = o => ((o.best || 1) + 1) / 2;

/* Checks a match sent by another phone before using it. */
const sane = (k, m) => {
  const R = A.rules[k];
  if (!m || typeof m !== 'object' || m.k !== k || !A.int(m.n, 1, 1e9) || !A.int(m.rev, 0, 1e6) || typeof m.id !== 'string' || m.id.length > 12 || typeof m.by !== 'string' || m.by.length > 12) return null;
  if (!Array.isArray(m.seats) || m.seats.length < R.seats[0] || m.seats.length > R.seats[1]) return null; const n = m.seats.length;
  if (!m.seats.every(s => s && typeof s.pid === 'string' && s.pid.length < 13 && typeof s.name === 'string' && (s.b === 0 || s.b === 1))) return null;
  if (!A.ints(m.sc, n, 0, 9) || !A.int(m.st, 0, n - 1) || !(m.over === null || A.int(m.over, -1, n - 1)) || !Array.isArray(m.q) || m.q.length > 20 || !m.q.every(x => typeof x === 'string' && x.length < 13)) return null;
  const o = A.opts(k, m.o), lv = R.levels.includes(m.lv) ? m.lv : R.levels[0] || ''; if (!R.ok(m.g, n, o)) return null;
  if (!Array.isArray(m.u) || m.u.length > 2 || !m.u.every(g => R.ok(g, n, o))) return null;
  if (!(m.ask === null || (m.ask && ['undo', 'draw'].includes(m.ask.k) && A.int(m.ask.s, 0, n - 1)))) return null;
  return { ...m, o, lv, seats: m.seats.map(s => ({ pid: s.pid, name: nice(s.name), b: s.b })), fresh: m.fresh ? 1 : 0 };
};
const newer = (a, b) => a.n !== b.n ? a.n > b.n : a.id !== b.id ? a.id > b.id : a.rev !== b.rev ? a.rev > b.rev : a.by > b.by;

/* cfg: { k, kind: 'bot' | 'two' | 'solo' | 'net', o, level, n (players), name, code, fresh } */
A.Match = class {
  constructor(host, cfg) {
    Object.assign(this, { host, k: cfg.k, R: A.rules[cfg.k], kind: cfg.kind, level: cfg.level, dead: false, busy: false, run: 0, due: 0, notice: '', prev: null, cover: -1, M: null, tick: 0, autoAt: 0, toldLast: false });
    this.o = A.opts(cfg.k, cfg.o); this.level = this.R.levels.includes(cfg.level) ? cfg.level : this.R.levels[Math.min(1, this.R.levels.length - 1)] || '';
    if (cfg.kind === 'net') return this.join(cfg);
    const C = this.R.colours, n = cfg.kind === 'solo' ? 1 : Math.max(this.R.seats[0], Math.min(this.R.seats[1], cfg.n || 2));
    const seats = Array.from({ length: n }, (_, i) => cfg.kind === 'bot' ? (i ? { pid: 'bot' + i, name: n === 2 ? 'Bot' : BOTS[i - 1], b: 1 } : { pid: 'me', name: 'You', b: 0 }) : { pid: 'p' + i, name: cfg.kind === 'solo' ? 'You' : C ? C[i] : 'Player ' + (i + 1), b: 0 });
    this.pid = cfg.kind === 'two' ? null : seats[0].pid; this.deal(seats, 0); this.beat();
  }
  /* ---- one phone ---- */
  deal(seats, st) {
    const n = seats.length; if (this.R.swap && st) { seats = seats.slice().reverse(); }
    this.M = { k: this.k, n: (this.M ? this.M.n : 0) + 1, id: uid(), rev: 0, by: this.pid || '', o: this.o, lv: this.level, seats, sc: new Array(n).fill(0), st, over: null, q: [], g: this.R.fresh(this.o, n, st, Math.random), u: [], ask: null, fresh: 1 };
    this.prev = null; this.settle(null);
  }
  round(M) { // the next game of a match: the start passes round, or the sides swap
    const n = M.seats.length, z = { ...M, st: (M.st + 1) % n }; if (this.R.swap) { z.seats = M.seats.slice().reverse(); z.sc = M.sc.slice().reverse(); }
    return { ...z, g: this.R.fresh(M.o, n, z.st, Math.random), u: [], ask: null, fresh: 1 };
  }
  get g() { return this.M && this.M.g; }
  get seat() { return this.M ? this.M.seats.findIndex(s => s.pid === this.pid) : -1; } // -1: watching, or sharing one phone
  /* Which seat this phone moves for. */
  get actor() { if (this.kind !== 'two') return Math.max(0, this.seat); const g = this.g; if (this.R.open) for (let s = 0; s < this.M.seats.length; s++) if (this.R.open(g, s)) return s; return g.t; }
  /* Which side of the board to look from. On one phone only the games with secrets, and carrom, turn round. */
  get side() { return this.kind !== 'two' || this.R.hidden || this.k === 'carrom' ? this.actor : 0; }
  here(pid) { return this.folks.some(p => p.pid === pid); }
  /* Whose move this phone may make right now. */
  can(s) {
    const g = this.g; if (this.dead || !g || g.w !== null || this.M.over !== null || this.busy || this.cover >= 0) return false;
    const open = this.R.open && this.R.open(g, s), waiting = this.R.open && this.M.seats.some((_, i) => this.R.open(g, i));
    if (!open && (waiting || g.t !== s)) return false;
    return this.kind === 'two' ? !this.M.seats[s].b : s === this.seat && !(this.M.ask && this.M.ask.s === s);
  }
  get mine() { return this.M !== null && this.can(this.actor); }
  move(v) { const s = this.actor; if (!this.can(s)) return false; return this.did(v, s, true); }
  did(v, seat, real) {
    const M = this.M, g = M.g, took = this.since ? A.now() - this.since : 0, z = this.R.play(g, v, { rnd: Math.random, o: M.o, seat, took: g.t === this.seat || this.kind !== 'net' ? took : 0 });
    if (!z) return false;
    if (this.kind === 'net' && this.R.open && this.R.open(g, seat) && this.runner() !== this.pid) { this.pre = { id: M.id, st: M.st, seat, v }; this.share({ x: this.pre }); this.host.fx('lock'); this.host.changed(); return true; }
    this.put(this.after(M, z, seat)); return true;
  }
  after(M, z, seat) { // the match once a game has moved on to z
    const x = { ...M, g: z, ask: null, fresh: 0, sc: M.sc.slice() };
    if (this.R.undo && !(z.ck)) x.u = [...M.u, this.R.bare(M.g)].slice(-2);
    if (z.w !== null) { if (z.w >= 0) x.sc[z.w]++; const w = x.sc.findIndex(s => s >= need(M.o)); if (w >= 0) x.over = w; else if (need(M.o) === 1) x.over = -1; }
    return x;
  }
  put(x) { const old = this.M; if (this.kind === 'net') { x.rev = old.rev + 1; x.by = this.pid; } this.M = x; this.settle(old); if (this.kind === 'net') { this.lobby = false; this.share({ g: x, x: null }); } }
  /* Something changed: make the noise, start the clock, wake the bot. */
  settle(old) {
    const M = this.M, g = M.g, same = old && old.id === M.id && !M.fresh; this.run++; this.busy = false; this.prev = same && g.m > old.g.m ? old.g : null; if (!same || g.m !== old.g.m) this.said = '';
    if (same && g.m > old.g.m) {
      let f = 'place'; try { f = this.R.fx(old.g, g); } catch (e) { /* a jump of several moves */ }
      if (f === 'win') f = g.w < 0 ? 'card' : this.seat >= 0 && g.w !== this.seat ? 'lose' : 'win'; this.host.fx(f);
      if (g.w === null && this.kind === 'net' && g.t === this.seat && old.g.t !== this.seat) this.host.fx('turn');
    } else if (same && g.m < old.g.m) this.host.fx('card'); else if (!old || M.fresh) this.host.fx('deal');
    if (!same || g.t !== old.g.t || g.m !== old.g.m) { this.since = A.now(); this.due = M.o.timer ? A.now() + M.o.timer * 1000 : 0; this.autoAt = A.now() + (this.R.dice ? 650 : 900); }
    if (g.w !== null) this.endAt = A.now();
    if (this.kind === 'two' && this.R.hidden && g.w === null) { const s = this.actor; if (s !== this.shown) this.cover = s; } this.shown = this.cover >= 0 ? this.shown : this.actor;
    this.host.changed(); this.bots();
  }
  uncover() { this.shown = this.cover; this.cover = -1; this.since = A.now(); this.due = this.M.o.timer ? A.now() + this.M.o.timer * 1000 : 0; this.host.changed(); }
  /* Who looks after the bots at a table: the first person sitting down who is still here. */
  runner() { const s = this.M.seats.find(s => !s.b && this.here(s.pid)); return s ? s.pid : this.folks[0] ? this.folks[0].pid : null; }
  bots() {
    const M = this.M, g = M.g; if (this.dead || g.w !== null || M.over !== null || this.thinking === this.run) return;
    if (this.kind === 'net' && this.runner() !== this.pid) return;
    const away = s => this.kind === 'net' && !M.seats[s].b && M.seats.length > 2 && this.gone[M.seats[s].pid] && A.now() - this.gone[M.seats[s].pid] > COVER * 1000, robot = s => M.seats[s].b || away(s);
    if (this.R.open) for (let s = 0; s < M.seats.length; s++) if (robot(s) && this.R.open(g, s)) return void this.did(this.R.first(g, s, M.o, Math.random), s);
    if (this.R.open && M.seats.some((_, s) => this.R.open(g, s))) return;
    const s = g.t; if (!robot(s)) return;
    const run = this.thinking = this.run, start = A.now(), wait = this.pace(), lv = M.seats[s].b ? M.lv : 'medium';
    this.host.think(this.k, g, this.R.levels.includes(lv) ? lv : this.R.levels[0], M.o, v => this.host.after(Math.max(0, wait - (A.now() - start)), () => { if (this.dead || run !== this.run) return; if (!this.did(v, s)) { const l = this.R.moves(g, M.o); if (l.length) this.did(l[0], s); } }));
  }
  /* How long to leave between moves, so you can see what happened. */
  pace() { if (this.k === 'carrom') return this.prev && this.film ? this.film + 500 : 900; if (this.k === 'snakes') return 1900; if (this.k === 'ludo') return this.g.d ? 900 : 1150; if (this.k === 'darts') return this.g.d.length ? 850 : 1700; if (this.k === 'cards') return 1300; if (this.k === 'sea') return 1000; return 600; }
  beat() {
    this.host.after(200, () => { if (this.dead) return; this.tick++; try { this.second(); } finally { this.beat(); } });
  }
  second() {
    if (this.kind === 'net' && this.tick % 4 === 0) this.watch();
    const M = this.M; if (!M || this.lobby || this.dead) return; const g = M.g, now = A.now();
    if (g.w !== null) { if (M.over === null && now - this.endAt > (this.kind === 'net' && this.runner() !== this.pid ? 5200 : 2800) && (this.kind !== 'net' || this.seat >= 0)) { const old = M, z = this.round(M); if (this.kind === 'net') this.put(z); else { this.M = z; this.shown = -1; this.settle(old); } } return; }
    if (M.over !== null || this.cover >= 0) return;
    if (this.tick % 5 === 0) this.bots();
    const mine = this.mine, a = this.R.auto && this.R.auto(g);
    if (a !== null && a !== undefined && mine && now > this.autoAt) return void this.did(a, this.actor);
    if (g.ck && g.m > 1) { const left = g.ck[g.t] - (now - this.since); if (left <= 0 && (mine || this.kind !== 'net') || left < -4000 && this.seat >= 0) return void this.did('flag', g.t); }
    if (M.o.timer && this.due) { const left = this.due - now; if (left <= 0 && mine || left < -5000 && this.kind === 'net' && this.runner() === this.pid) { this.due = now + M.o.timer * 1000; const s = mine ? this.actor : g.t; let v; if (this.R.open && this.R.open(g, s)) v = this.R.first(g, s, M.o, Math.random); else if (this.R.open && M.seats.some((_, i) => this.R.open(g, i))) { const i = M.seats.findIndex((_, i) => this.R.open(g, i)); return void this.did(this.R.first(g, i, M.o, Math.random), i); } else { const l = this.R.moves(g, M.o); v = l.length ? A.pick(l, Math.random) : this.R.bot(g, 'easy', M.o, Math.random); } if (this.did(v, s) && mine) this.host.toast('Out of time, so a move was played for you'); } }
  }
  /* ---- things you can ask for ---- */
  undo() {
    const M = this.M; if (!this.R.undo || !M || M.g.w !== null) return; if (M.g.ck) return this.host.toast('No take-backs with a clock');
    if (this.kind === 'net') { if (!M.u.some(g => g.t === this.seat)) return this.host.toast('There’s nothing to take back'); this.ask('undo'); return this.host.toast('Asked if you can take that back'); }
    let i = M.u.length - 1; if (this.kind === 'bot') while (i >= 0 && M.u[i].t !== this.seat) i--;
    if (i < 0) return this.host.toast('There’s nothing to take back'); this.back(i);
  }
  back(i) { const M = this.M, g = M.u[i], x = { ...M, g, u: M.u.slice(0, i), ask: null, fresh: 0 }; if (this.kind === 'net') this.put(x); else { const old = this.M; this.M = x; this.settle(old); } }
  ask(k) { if (this.seat < 0 || this.kind !== 'net') return; this.put({ ...this.M, ask: k ? { k, s: this.seat } : null, fresh: 0 }); }
  offer() { this.ask('draw'); this.host.toast('Draw offered'); }
  answer(yes) { const M = this.M, a = M.ask; if (!a || a.s === this.seat || this.seat < 0) return; if (!yes) return this.ask(null); if (a.k === 'draw') return this.put(this.after(M, { ...M.g, m: M.g.m + 1, w: -1, why: 'agree' })); let i = M.u.length - 1; while (i >= 0 && M.u[i].t !== a.s) i--; if (i >= 0) this.back(i); else this.ask(null); }
  quit() { // give up: with more than two playing, a bot takes over
    const M = this.M, s = this.kind === 'two' ? M.g.t : this.seat; if (s < 0 || M.g.w !== null) return;
    if (M.seats.length === 2) return this.put(this.after(M, { ...M.g, m: M.g.m + 1, w: 1 - s, why: 'quit', l: this.R.k === 'four' ? -1 : null }));
    if (this.kind === 'net') { const seats = M.seats.slice(); seats[s] = { pid: 'x' + this.pid.slice(0, 7), name: M.seats[s].name, b: 1 }; this.put({ ...M, seats, fresh: 0 }); }
  }
  again() { if (this.kind === 'net') return this.start(); const s = this.M.seats, n = s.length; this.shown = -1; this.deal(this.R.swap && this.M.st ? s.slice().reverse() : s, (this.M.st + 1) % n); }

  /* ---- a table ---- */
  join(cfg) {
    this.name = nice(cfg.name); this.folks = []; this.gone = {}; this.lobby = true; this.code = cfg.code; this.fresh = !!cfg.fresh; this.up = false; this.peers = new Map(); this.my = {}; this.saved = null; this.tries = 0; this.awayT = 0; this.nb = 0;
    this.pid = this.host.store('pid'); if (!this.pid) { this.pid = uid(); this.host.keep('pid', this.pid); }
    let t = A.now(); try { const s = JSON.parse(this.host.store('seat_' + this.k) || 'null'); if (s && s.code === this.code && t - s.t < 6e5) t = s.t; } catch (e) { /* start afresh */ } this.host.keep('seat_' + this.k, JSON.stringify({ code: this.code, t }));
    this.share({ on: true, pid: this.pid, name: this.name, t, s: { o: this.o, b: 0, lv: this.level } }); this.connect(); this.beat();
  }
  connect() {
    if (this.dead) return; const w = this.wait = (this.wait || 0) + 1; this.up = false; if (this.wire) this.wire.close();
    this.wire = this.host.dial(this.k, this.code, this.fresh, { text: t => { if (w === this.wait) this.heard(t); }, closed: c => { if (w === this.wait) this.lost(c); } });
  }
  heard(t) {
    let m; try { m = JSON.parse(t); } catch (e) { return; }
    if (typeof m.me === 'string') { this.peers = new Map(Object.entries(m.all || {})); this.meId = m.me; this.peers.delete(m.me); this.saved = m.game; this.up = true; this.fresh = false; this.tries = 0; this.awayT = 0; this.wire.send(JSON.stringify(this.my)); } else if (m.gone) this.peers.delete(m.id); else if (m.set && typeof m.set === 'object') { const o = { ...(this.peers.get(m.id) || {}), ...m.set }; for (const k of Object.keys(o)) if (o[k] === null) delete o[k]; this.peers.delete(m.id); this.peers.set(m.id, o); }
    this.sync();
  }
  lost(c) {
    this.up = false; if (c === 4001) { this.code = A.freshCode(); this.host.keep('seat_' + this.k, JSON.stringify({ code: this.code, t: A.now() })); this.host.changed(); return this.connect(); }
    if (c === 4002 || c === 4003) { this.refused = c === 4002 ? 'That table is full. Try another one.' : 'That code doesn’t look right.'; this.close(); return this.host.changed(); }
    const w = this.wait; this.host.after(Math.min(5000, 400 * 2 ** this.tries++), () => { if (w === this.wait) this.connect(); }); this.sync();
  }
  /* The app or page has been in the background. */
  woke(ms) { if (this.kind === 'net' && !this.dead && (!this.up || ms > 8000)) this.connect(); }
  share(p) { for (const [k, v] of Object.entries(p)) if (v === null) delete this.my[k]; else this.my[k] = v; if (this.up) this.wire.send(JSON.stringify(p)); }
  setting(o, b, lv) { this.o = A.opts(this.k, o); if (b !== undefined) this.nb = b; if (lv) this.level = lv; this.share({ s: { o: this.o, b: this.nb, lv: this.level } }); this.sync(true); }
  get isHost() { return !!this.folks[0] && this.folks[0].pid === this.pid; }
  get plan() { const s = this.folks[0] && this.folks[0].s || {}, max = this.R.seats[1]; return { o: A.opts(this.k, s.o), b: this.R.levels.length || this.R.dice ? (A.int(s.b, 0, max - 1) ? s.b : 0) : 0, lv: this.R.levels.includes(s.lv) ? s.lv : this.R.levels[Math.min(1, this.R.levels.length - 1)] || '' }; }
  sync(force) {
    if (this.dead) return; const by = new Map(); by.set(this.pid, { pid: this.pid, name: this.name, t: this.my.t, s: this.my.s, x: this.my.x });
    for (const p of this.peers.values()) if (p.on === true && typeof p.pid === 'string' && p.pid.length < 13 && p.pid !== this.pid) by.set(p.pid, { pid: p.pid, name: nice(p.name), t: +p.t || 0, s: p.s, g: p.g, x: p.x });
    const was = this.folks.map(p => p.pid + p.name).join(); this.folks = [...by.values()].sort((a, z) => a.t - z.t || (a.pid < z.pid ? -1 : 1));
    let g = this.M; for (const p of this.folks) if (p.pid !== this.pid && p.g) { if (g && p.g.id === g.id && p.g.rev === g.rev && p.g.by === g.by) continue; const x = sane(this.k, p.g); if (x && (!g || newer(x, g))) g = x; }
    if (!g && this.saved) { const x = sane(this.k, this.saved); if (x && x.over === null) g = x; } this.saved = null;
    if (g && g !== this.M) { const old = this.M; this.M = g; if (!old || old.id !== g.id) { this.lobby = false; } if (this.pre && (g.id !== this.pre.id || g.st !== this.pre.st || !this.R.open(g.g, this.pre.seat))) { this.pre = null; this.share({ x: null }); } this.share({ g }); if (old && old.ask && !g.ask && old.id === g.id && old.ask.s === this.seat && g.g.w === null && g.g.m <= old.g.m) this.host.toast(g.g.m < old.g.m ? 'Move taken back' : 'They said no'); this.settle(old); }
    /* Moves made at the same time as someone else's, such as setting up a fleet, go through one phone. */
    if (this.M && this.R.open && this.M.over === null && this.runner() === this.pid) for (const p of this.folks) { const x = p.x; if (x && x.id === this.M.id && x.st === this.M.st && A.int(x.seat, 0, this.M.seats.length - 1) && this.M.seats[x.seat].pid === p.pid && this.R.open(this.M.g, x.seat)) this.did(x.v, x.seat); }
    if (force || was !== this.folks.map(p => p.pid + p.name).join() || this.upWas !== this.up || this.sWas !== JSON.stringify(this.plan)) { this.upWas = this.up; this.sWas = JSON.stringify(this.plan); this.host.changed(); }
  }
  start() {
    const F = this.folks, R = this.R, P = this.plan, max = R.seats[1], M = this.M; let ids = F.map(p => p.pid), q = [], st = 0;
    if (max === 2) {
      if (ids.length < 2) return this.host.toast('You need another player');
      if (M && M.over !== null) { // winner stays on
        const w = Math.max(0, M.over), stay = M.seats[w].pid, lose = M.seats[1 - w].pid, wait = [...new Set([...M.q.filter(p => this.here(p)), ...ids])].filter(p => p !== stay && p !== lose), line = [...wait, ...(this.here(lose) ? [lose] : [])]; ids = this.here(stay) ? [stay] : []; while (ids.length < 2 && line.length) ids.push(line.shift()); if (ids.length < 2) return; q = line; if (w === 1) ids.reverse();
        if (R.swap) { ids.reverse(); } st = R.swap ? 0 : 1 - M.st;
      } else { q = ids.slice(2); ids = ids.slice(0, 2); }
    } else { q = ids.slice(max); ids = ids.slice(0, max); }
    const seats = ids.map(id => ({ pid: id, name: F.find(p => p.pid === id).name, b: 0 })); let b = 0; if (max > 2) while (seats.length < max && b < P.b) { seats.push({ pid: 'bot' + ++b, name: BOTS[b - 1], b: 1 }); }
    if (seats.length < R.seats[0]) return this.host.toast(max > 2 ? 'You need another player, or add a computer one' : 'You need another player');
    const n = seats.length; if (max > 2 && M) st = (M.st + 1) % n; const top = Math.max(M ? M.n : 0, ...F.map(p => p.g && A.int(p.g.n, 0, 1e9) ? p.g.n : 0)), old = M;
    this.M = { k: this.k, n: top + 1, id: uid(), rev: 0, by: this.pid, o: P.o, lv: P.lv, seats, sc: new Array(n).fill(0), st, over: null, q, g: R.fresh(P.o, n, st, Math.random), u: [], ask: null, fresh: 1 }; this.lobby = false; this.share({ g: this.M, x: null }); this.settle(old); this.sync();
  }
  toLobby() { this.lobby = true; this.host.changed(); }
  watch() {
    const now = A.now(), M = this.M; let note = '';
    if (!this.up) { this.awayT ||= now; if (now - this.awayT > 2500) note = 'Reconnecting…'; } else if (M && !this.lobby && M.over === null) {
      for (const s of M.seats) if (!s.b) { if (this.here(s.pid)) delete this.gone[s.pid]; else this.gone[s.pid] ||= now; }
      const i = M.seats.findIndex(s => !s.b && s.pid !== this.pid && this.gone[s.pid]);
      if (i >= 0) {
        const s = M.seats[i], left = Math.ceil((M.seats.length === 2 ? PATIENCE : COVER) - (now - this.gone[s.pid]) / 1000);
        if (M.seats.length === 2) { if (left > 0) note = `${s.name} dropped off. Waiting ${left}s`; else if (this.seat >= 0 || (!this.here(M.seats[1 - i].pid) && this.isHost)) return this.put({ ...M, over: 1 - i, fresh: 0, ask: null }); } else note = left > 0 ? `${s.name} dropped off. Waiting ${left}s` : `${s.name} is away, so a bot is playing for them`;
      }
    }
    if (note !== this.notice) { this.notice = note; this.host.changed(); }
  }
  close() { this.dead = true; this.wait = (this.wait || 0) + 1; if (this.wire) this.wire.close(); this.wire = null; }
  leave() { if (this.kind === 'net') { this.share({ on: null }); this.host.keep('seat_' + this.k, null); } this.close(); }

  /* ---- everything a screen needs ---- */
  names() { return this.M.seats.map((s, i) => (i === this.seat && this.kind !== 'two' ? 'You' : s.name)); }
  snap() {
    const R = this.R, base = { k: this.k, title: R.title, kind: this.kind, code: this.code || '', up: this.up || false, notice: this.notice, refused: this.refused || '', lobby: this.kind === 'net' && (this.lobby || !this.M), invite: R.invite };
    if (this.kind === 'net') { const P = this.plan, more = !!(this.M && this.M.over !== null); Object.assign(base, { folks: this.folks.map((p, i) => ({ name: p.name + (p.pid === this.pid ? ' (you)' : ''), note: i === 0 ? 'Host' : i >= R.seats[1] ? 'Next up' : '' })), host: this.isHost, hostName: this.folks[0] ? this.folks[0].name : '', o: P.o, bots: P.b, lv: P.lv, maxBots: R.seats[1] > 2 ? R.seats[1] - 1 : 0, more, ready: this.folks.length + (R.seats[1] > 2 ? P.b : 0) >= R.seats[0], says: A.says(this.k, P.o) }); }
    if (!this.M) return base;
    const M = this.M, g = M.g, N = this.names(), mine = this.mine, side = this.side, actor = this.actor, watching = this.kind === 'net' && this.seat < 0, over = M.over !== null;
    const setting = R.open && M.seats.some((_, i) => R.open(g, i)), who = N[g.t], v = { side, mine, o: M.o, watching };
    let t = '', warn = false; const ex = R.prompt ? R.prompt(g, M.o) : '';
    if (this.notice) { t = this.notice; warn = true; } else if (g.w !== null) t = over ? '' : g.w < 0 ? 'A draw' : N[g.w] === 'You' ? 'You win that one' : `${N[g.w]} wins that one`; else if (M.ask && M.ask.s === this.seat) t = 'Waiting for an answer'; else if (setting) t = mine ? 'Place your ships' : 'Waiting for the other fleet'; else if (mine) { t = this.kind === 'two' ? `${who} to play` : this.kind === 'solo' ? '' : 'Your go'; if (ex) t += (t ? '. ' : '') + ex; } else t = M.seats[g.t].b && this.kind !== 'net' && M.seats.length === 2 ? 'The bot is thinking' : `${watching ? 'Watching. ' : ''}${who}’s go`;
    let end = null;
    if (over) { const w = M.over, more = this.kind === 'net' && R.seats[1] === 2 && this.folks.length > 2, can = this.kind !== 'net' || this.folks.length + (R.seats[1] > 2 ? this.plan.b : 0) >= R.seats[0], why = g.w === null ? 'The other player dropped off' : g.why === 'quit' ? `${N[1 - g.w]} gave up` : g.why === 'agree' ? 'You both agreed' : g.why === 'time' ? `${N[1 - g.w]} ran out of time` : R.why(g), tally = need(M.o) > 1 && g.w !== null ? (M.seats.length === 2 ? `${Math.max(...M.sc)} to ${Math.min(...M.sc)}` : `Won ${A.s(Math.max(...M.sc), 'game')}`) : ''; end = { title: this.kind === 'solo' ? `Finished in ${A.s(g.thr[0], 'dart')}` : w < 0 ? 'A draw' : N[w] === 'You' ? 'You win' : `${N[w]} wins`, sub: this.kind === 'solo' ? (g.top[0] ? `Best go: ${g.top[0]}` : '') : [why, tally].filter(Boolean).join('. '), main: can ? (more ? 'Next player' : 'Play again') : 'Back to the table', can, won: w === this.seat }; }
    return Object.assign(base, {
      id: M.id + '/' + M.st, m: g.m, fresh: !!M.fresh, side, actor, mine, watching, warn, t, said: !over && !setting && R.say ? R.say(g, N, M.o) : '', end, turn: g.w === null && !over ? g.t : -1, setting: !!setting,
      seats: M.seats.map((s, i) => ({ name: N[i], bot: !!s.b, off: this.kind === 'net' && !s.b && !this.here(s.pid), sc: need(M.o) > 1 ? M.sc[i] : -1 })),
      ask: M.ask && M.ask.s !== this.seat && this.seat >= 0 ? (M.ask.k === 'undo' ? `${N[M.ask.s]} wants to take back a move` : `${N[M.ask.s]} is offering a draw`) : '', askYes: M.ask && M.ask.k === 'undo' ? 'Let them' : 'Accept',
      undo: !!R.undo && !watching && !g.ck, draw: !!R.draw && this.kind === 'net' && !watching, quit: !watching && this.kind !== 'solo' && g.w === null && (M.seats.length === 2 || this.kind === 'net'), cover: this.cover >= 0 ? N[this.cover] : '',
      timer: M.o.timer || 0, clock: g.ck || null, due: this.due, since: this.since, v: R.view(g, v), old: this.prev ? this.prev.m : -1,
    });
  }
  /* Carrom: the last shot as a film, seen from this side of the board. */
  replay() { const g = this.g; if (this.k !== 'carrom' || !this.prev || this.prev.m + 1 !== g.m || !g.l || g.why === 'quit') return null; const f = this.R.film(this.prev, g.l, this.side === 1); this.film = f.frames.length * 1000 / 60; return f; }
};
/* The options in words. */
A.says = (k, o) => A.rules[k].opts.map(x => x.v ? (x.k === 'timer' && !o.timer ? '' : x.k === 'best' || x.k === 'fleet' || x.k === 'pts' || x.k === 'from' ? (x.v.find(p => p[0] === o[x.k]) || [])[1] : x.k === 'clock' ? (o.clock ? `${o.clock} minute clock` : 'no clock') : x.k === 'timer' ? `${o.timer} seconds a go` : `${x.t.toLowerCase()} ${(x.v.find(p => p[0] === o[x.k]) || [])[1]}`) : o[x.k] ? x.t.toLowerCase() : '').filter(Boolean).join(', ').replace(/^./, c => c.toUpperCase());
/* A game's front page, for either screen. */
A.about = () => A.order.map(k => { const R = A.rules[k]; return { k, title: R.title, note: R.note, seats: R.seats, solo: !!R.solo, hidden: !!R.hidden, levels: R.levels.map(l => [l, LEVEL[l]]), opts: R.opts.map(x => ({ k: x.k, t: x.t, n: x.n || '', v: x.v || null, d: x.d })), help: R.help, board: R.board ? R.board() : null }; });
A.think = (k, g, lv, o) => A.rules[k].bot(g, lv, o, Math.random);
})();

// Lets the Swift checks use a WebSocket on Linux: lines in are sent, lines out are received.
const ws = new WebSocket(process.argv[2]), out = s => process.stdout.write(s + '\n');
ws.onopen = () => {}; ws.onmessage = e => out('T' + e.data); ws.onclose = e => { out('C' + e.code); process.exit(0); }; ws.onerror = () => {};
require('readline').createInterface({ input: process.stdin }).on('line', l => { if (l === 'X') ws.close(); else ws.send(l.slice(1)); }).on('close', () => process.exit(0));

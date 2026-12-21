// Relais de test sur ce PC, sans rien installer : node relais/local.mjs [port] [retard en ms] [code imposé]
// Même cœur que la version Cloudflare. N écoute que ce PC (127.0.0.1).
import http from "node:http";
import { createHash } from "node:crypto";
import { accueille, lisCode, MAX_OCTETS, nouveauCode, part, place, transmet } from "./src/coeur.js";

const PORT = Number(process.argv[2] || 8787);
const RETARD = Number(process.argv[3] || 0); // simule la distance
const CODE = lisCode(process.argv[4]);
const salons = new Map();

function trame(op, d) {
  const n = d.length;
  const t = n < 126 ? Buffer.from([0x80 | op, n]) : Buffer.from([0x80 | op, 126, n >> 8, n & 255]);
  return Buffer.concat([t, d]);
}

const serveur = http.createServer((q, r) => r.end("Relais Robot Arena (local)"));
serveur.on("upgrade", (q, s) => {
  const u = new URL(q.url, "http://x");
  if (u.pathname !== "/partie" || !q.headers["sec-websocket-key"]) return s.destroy();
  s.setNoDelay(true);
  s.on("error", () => {});
  const cle = createHash("sha1").update(q.headers["sec-websocket-key"] + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").digest("base64");
  s.write(`HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: ${cle}\r\n\r\n`);
  const ecrit = (t) => { if (!s.destroyed && s.writable) s.write(t); };
  const moi = {
    id: 0,
    envoie: (d) => {
      const t = typeof d === "string" ? trame(1, Buffer.from(d)) : trame(2, Buffer.from(d));
      if (RETARD) setTimeout(ecrit, RETARD, t); else ecrit(t);
    },
    ferme: (c, r) => { ecrit(trame(8, Buffer.concat([Buffer.from([c >> 8, c & 255]), Buffer.from(r)]))); s.end(); },
  };
  const hote = !u.searchParams.has("code");
  let code = lisCode(u.searchParams.get("code"));
  if (hote) do code = CODE && !salons.has(CODE) ? CODE : nouveauCode(); while (salons.has(code));
  const l = salons.get(code) || [];
  const p = place(l, hote);
  if (p.refus) {
    moi.envoie(JSON.stringify({ t: "refus", raison: p.refus }));
    setTimeout(() => moi.ferme(4000, p.refus), RETARD + 20);
    return;
  }
  moi.id = p.id;
  l.push(moi);
  salons.set(code, l);
  accueille(l, moi.id, code);
  console.log(`${code} : joueur ${moi.id} arrive`);

  let tampon = Buffer.alloc(0), morceaux = [];
  s.on("data", (d) => {
    tampon = Buffer.concat([tampon, d]);
    for (;;) {
      if (tampon.length < 2) return;
      const fin = tampon[0] & 128, op = tampon[0] & 15;
      let n = tampon[1] & 127, o = 2;
      if (n === 126) { if (tampon.length < 4) return; n = tampon.readUInt16BE(2); o = 4; }
      else if (n === 127) { if (tampon.length < 10) return; n = Number(tampon.readBigUInt64BE(2)); o = 10; }
      if (n > MAX_OCTETS || !(tampon[1] & 128)) return s.destroy();
      if (tampon.length < o + 4 + n) return;
      const masque = tampon.subarray(o, o + 4);
      const c = Buffer.from(tampon.subarray(o + 4, o + 4 + n));
      for (let i = 0; i < n; i++) c[i] ^= masque[i & 3];
      tampon = tampon.subarray(o + 4 + n);
      if (op === 8) return moi.ferme(1000, "");
      if (op === 9) { ecrit(trame(10, c)); continue; }
      if (op === 10) continue;
      morceaux.push(c);
      if (!fin) continue;
      const m = new Uint8Array(Buffer.concat(morceaux));
      morceaux = [];
      if (op !== 1) transmet(salons.get(code) || [], moi.id, m.buffer);
    }
  });
  s.on("close", () => {
    const reste = (salons.get(code) || []).filter((c) => c !== moi);
    if (moi.id === 1 || !reste.length) salons.delete(code); else salons.set(code, reste);
    part(reste, moi.id);
    console.log(`${code} : joueur ${moi.id} part`);
  });
});
serveur.listen(PORT, "127.0.0.1", () => console.log(`Relais prêt sur ws://127.0.0.1:${PORT}`));

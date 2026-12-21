// Relais ROBOT ARENA sur Cloudflare : un Worker reçoit les connexions, un Durable Object par partie tient le salon.
import { DurableObject } from "cloudflare:workers";
import { accueille, lisCode, nouveauCode, part, place, transmet } from "./coeur.js";

export default {
  async fetch(req, env) {
    const u = new URL(req.url);
    if (u.pathname !== "/partie") return new Response("Relais Robot Arena");
    if (req.headers.get("Upgrade") !== "websocket") return new Response("WebSocket attendu", { status: 426 });
    const va = (code, hote) => {
      const v = new URL(u);
      v.search = `?code=${code}&hote=${hote ? 1 : 0}`;
      return env.SALON.get(env.SALON.idFromName(code)).fetch(new Request(v, req));
    };
    if (u.searchParams.has("code")) return va(lisCode(u.searchParams.get("code")) || "0000", false);
    for (let i = 0; i < 6; i++) {
      const r = await va(nouveauCode(), true);
      if (r.status !== 409) return r; // 409 : ce code sert déjà
    }
    return new Response("Pas de code libre", { status: 503 });
  },
};

export class Salon extends DurableObject {
  clients() {
    return this.ctx.getWebSockets().filter((ws) => ws.readyState === 1).map((ws) => ({
      id: ws.deserializeAttachment()?.id,
      envoie: (d) => { try { ws.send(d); } catch {} },
      ferme: (c, r) => { try { ws.close(c, r); } catch {} },
    }));
  }

  async fetch(req) {
    const u = new URL(req.url);
    const hote = u.searchParams.get("hote") === "1";
    const p = place(this.clients(), hote);
    if (p.refus === "occupe") return new Response("occupé", { status: 409 });
    const [client, serveur] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(serveur);
    serveur.serializeAttachment({ id: p.id ?? 0 });
    if (p.refus) {
      serveur.send(JSON.stringify({ t: "refus", raison: p.refus }));
      serveur.close(4000, p.refus);
    } else accueille(this.clients(), p.id, u.searchParams.get("code"));
    return new Response(null, { status: 101, webSocket: client });
  }

  webSocketMessage(ws, m) {
    const id = ws.deserializeAttachment()?.id;
    if (id && typeof m !== "string") transmet(this.clients(), id, m);
  }

  webSocketClose(ws) { this.sort(ws); }
  webSocketError(ws) { this.sort(ws); }

  sort(ws) {
    const id = ws.deserializeAttachment()?.id;
    if (!id) return;
    ws.serializeAttachment({ id: 0 }); // une seule fois, même si la fermeture et une erreur arrivent toutes les deux
    try { ws.close(1000); } catch {}
    part(this.clients(), id);
  }
}

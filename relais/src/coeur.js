// Cœur du relais, commun à Cloudflare (worker.js) et au test sur un PC (local.mjs).
// Il ne connaît rien au jeu : il fait passer les messages entre les joueurs d un même salon.
//   joueur n° 1 = celui qui a créé la partie (son PC fait l arbitre)
//   un joueur -> relais : [destinataire, ...données]   (0 = tous les autres ; ignoré sauf pour le n° 1)
//   relais -> joueur    : [expéditeur, ...données]
//   messages texte (JSON) : ceux du relais lui-même (bienvenue, entre, sort, fin, refus)

export const MAX_JOUEURS = 8;
export const MAX_OCTETS = 65536;
const LETTRES = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"; // sans I, O, 0, 1 : on les confond
const ENTREE = /^[A-HJ-NP-Z2-9]{4}$/;

export function nouveauCode() {
  const a = crypto.getRandomValues(new Uint8Array(4));
  return Array.from(a, (n) => LETTRES[n % LETTRES.length]).join("");
}

export function lisCode(s) {
  const c = (s || "").toUpperCase();
  return ENTREE.test(c) ? c : "";
}

// clients : [{id, envoie(donnée), ferme(code, raison)}]. Renvoie {id} ou {refus}.
export function place(clients, hote) {
  if (hote) return clients.length ? { refus: "occupe" } : { id: 1 };
  if (!clients.some((c) => c.id === 1)) return { refus: "inconnu" };
  if (clients.length >= MAX_JOUEURS) return { refus: "complet" };
  for (let id = 2; ; id++) if (!clients.some((c) => c.id === id)) return { id };
}

export function accueille(clients, id, code) {
  for (const c of clients) {
    if (c.id === id) c.envoie(JSON.stringify({ t: "bienvenue", id, code }));
    else if (c.id === 1) c.envoie(JSON.stringify({ t: "entre", id }));
  }
}

export function transmet(clients, de, octets) {
  if (octets.byteLength < 2 || octets.byteLength > MAX_OCTETS) return;
  const m = new Uint8Array(octets.slice(0));
  const pour = m[0];
  m[0] = de;
  for (const c of clients) {
    if (c.id === de) continue;
    if (de !== 1 ? c.id === 1 : pour === 0 || pour === c.id) c.envoie(m);
  }
}

// le n° 1 est parti : plus d arbitre, la partie s arrête pour tout le monde
export function part(clients, id) {
  for (const c of clients) {
    if (c.id === id) continue;
    if (id === 1) {
      c.envoie(JSON.stringify({ t: "fin" })); // la fermeture seule n arrive pas toujours jusqu au joueur
      c.ferme(4001, "fin");
    } else if (c.id === 1) c.envoie(JSON.stringify({ t: "sort", id }));
  }
}

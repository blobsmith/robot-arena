# ROBOT ARENA

Battle royale de robots sur Mars, fait avec **Godot 4.7.2**.

Tu choisis ton perso et la difficulté, tu sors de l'usine de robots, d'un silo, d'une capsule ou d'un hangar, puis tu dois trouver le code du coffre
(sur le rover), ouvrir la chambre froide du laboratoire, prendre la clef, entrer dans le rayon de la navette et décoller avant les autres robots.
La mission continue dans la station orbitale : nettoyer le quai, relancer l'usine, traverser l'anneau, trouver le code au poste de commandement, puis redémarrer le réacteur avec la clef.
Mission 3 (Mission > Vol) : monter à bord d'un chasseur dans le hangar de la station, décoller, traverser les astéroïdes et repousser trois vagues de chasseurs rouges.
Mission 4 (Mission > Base) : se poser dans l'astéroïde des robots rouges, détruire les trois relais de la mine, passer le Bastion du carrefour, vaincre Goliath (9 m), puis s'enfuir avant l'explosion.
Attention aux drones, aux Bastions (robots tourelles à quatre pattes) et aux autres robots ! Et ne t'éloigne pas trop : l'image grésille, puis le signal se perd et ton robot s'éteint.

## Lancer le jeu

- Ouvrir le dossier avec Godot 4.7.2 (`project.godot`), puis F5.
- Sur un PC sans carte graphique dédiée, choisis **Graphismes : Bas** dans le menu de départ.
- Ou sous Windows : `jouer.bat` (jeu) / `editeur.bat` (éditeur).

## Commandes

| Action | Manette | Clavier / souris |
| --- | --- | --- |
| Bouger / caméra | sticks | WASD / souris |
| Sauter · courir · s'accroupir | ✕ · L3 · R3 | Espace · Maj · Ctrl |
| Tirer · viser | R2 · L2 | clic gauche · clic droit |
| Changer d'arme | R1 / L1 | E |
| Recharger / utiliser (portes, rover…) | □ | R |
| Conduire le rover : gaz / frein · volant | stick gauche ↑ ↓ · ← → | W / S · A / D |
| Descendre du rover | □ ou ✕ | R ou Espace |
| Bouclier : appui court, un mur | ○ | Q |
| Modeler le bouclier : tenir, regarder en haut (rampe), en face (mur) ou en bas (étage), relâcher | ○ | Q |
| Carte | Créer / pavé tactile | M |
| Pause (difficulté, graphismes, retour au menu) | Options | Échap |

Touches d'un clavier QWERTZ ou QWERTY. Sur un AZERTY, ce sont les mêmes places : ZQSD pour bouger, A pour le bouclier ; le jeu affiche les bonnes lettres.

## Jouer en ligne

Mode Élimination, 4 contre 4 : les robots prennent les places libres. Dans le menu, **En ligne** (○ ou L) :
l'un crée la partie et donne son code à 4 caractères, les autres le tapent. Le PC du créateur est l'arbitre ;
un petit relais fait passer les messages entre les joueurs.

- Essai sur un seul PC : `jouer_a_deux.bat` (deux fenêtres, par Internet).
- `relais/src/worker.js` : le relais, en service sur Cloudflare (`npx wrangler deploy` dans `relais/` pour le mettre à jour).
- `relais/local.mjs` : le même sur son PC (`node relais/local.mjs`, puis lancer le jeu avec `-- --relais=ws://127.0.0.1:8787`).

## Organisation

- `scripts/` : tout le code du jeu (GDScript)
- `shaders/` : shaders (sol martien, ciel, bouclier…)
- `relais/` : le relais du jeu en ligne
- `assets/` : modèles 3D, animations, armes

Les modèles 3D et les animations viennent de sites tiers (Mixamo, etc.) et gardent leur propre licence.

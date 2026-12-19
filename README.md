# ROBOT ARENA

Battle royale de robots sur Mars, fait avec **Godot 4.7.2**.

Tu choisis ton perso et la difficulté, tu sors du module de départ, puis tu dois trouver le code du coffre
(sur le rover), ouvrir le coffre du Bunker 7, rapporter la boîte et faire décoller la fusée avant les autres robots.
Attention aux drones, aux tourelles et aux autres robots !

## Lancer le jeu

- Ouvrir le dossier avec Godot 4.7.2 (`project.godot`), puis F5.
- Sur un PC sans carte graphique dédiée, choisis **Graphismes : Bas** dans le menu de départ.
- Ou sous Windows : `jouer.bat` (jeu) / `editeur.bat` (éditeur).

## Commandes

| Action | Manette | Clavier / souris |
| --- | --- | --- |
| Bouger / caméra | sticks | ZQSD / souris |
| Sauter · courir · s'accroupir | ✕ · L3 · R3 | Espace · Maj · Ctrl |
| Tirer · viser | R2 · L2 | clic gauche · clic droit |
| Changer d'arme | R1 / L1 | E / A |
| Recharger / utiliser (portes, rover…) | □ | R |
| Épée | △ | F |
| Construction | ○ | B |
| Carte | Créer / pavé tactile | M |
| Pause (difficulté, graphismes, retour au menu) | Options | Échap |

## Organisation

- `scripts/` : tout le code du jeu (GDScript)
- `shaders/` : shaders (sol martien, ciel, bouclier…)
- `assets/` : modèles 3D, animations, armes

Les modèles 3D et les animations viennent de sites tiers (Mixamo, etc.) et gardent leur propre licence.

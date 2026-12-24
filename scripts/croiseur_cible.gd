class_name CroiseurCible
extends Vaisseau
# Une pièce du croiseur que l on peut viser et détruire : générateur, tourelle, joint, réacteur.
# Elle se comporte comme un chasseur ennemi pour la visée, les tirs et les missiles, mais elle suit son module.

var croiseur: VolCroiseur
var sur: Node3D                 # module qui la porte
var place := Vector3.ZERO       # dans le repère du module
var dehors := Vector3.UP        # d où on la voit bien, dans le repère du module
var sorte := ""                 # generateur, tourelle, joint, reacteur
var numero := 0
var piece: GeometryInstance3D   # s allume quand elle est touchée
var _vue := true
var _revoir := 0.0
var _cachee := 0.0              # secondes sans être visible du joueur

func _init(c: VolCroiseur, s: String, module: Node3D, p: Vector3, d: Vector3, pv: float, r: float, n: int) -> void:
	croiseur = c
	vol = c.vol
	genre = "croiseur"
	sorte = s
	nom = {"generateur": "Générateur", "tourelle": "Tourelle", "joint": "Joint", "reacteur": "Réacteur"}[s]
	sur = module
	place = p
	dehors = d.normalized()
	coque = pv
	coque_max = pv
	cible_r = r
	vit = 0.0
	numero = n

func avant() -> Vector3: return Vector3.ZERO      # elle ne vole pas : personne ne cherche à se placer derrière elle

func suis(dt: float) -> void:
	var p := sur.global_transform * place
	if dt > 0.0 and is_inside_tree(): vel = vel.lerp((p - global_position) / dt, 0.25)
	global_position = p
	_touche = maxf(_touche - dt * 5.0, 0.0)
	if piece: piece.set_instance_shader_parameter("touche", _touche * 0.6)
	_revoir -= dt
	if _revoir <= 0.0 and vol.joueur.vivant:
		_revoir = 0.15
		_vue = croiseur.degage(vol.joueur.global_position, p, cible_r + 3.0)
	_cachee = 0.0 if _vue else _cachee + dt

func expose() -> bool: return _vue
func principale() -> bool: return sorte != "tourelle"

func _explose(par: Vaisseau) -> void:
	vivant = false
	if piece: piece.set_instance_shader_parameter("touche", 0.0)
	detruit.emit(self, par)

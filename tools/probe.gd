extends SceneTree
func _init() -> void:
	var m = load("res://scripts/mars.gd").new()
	for c in [Vector2(-48,168), Vector2(-45,165), Vector2(-60,160), Vector2(-35,175), Vector2(-75,150), Vector2(30,170), Vector2(-20,-127), Vector2(17,-127)]:
		var lo := 1e9
		var hi := -1e9
		for dx in range(-6, 7, 2):
			for dz in range(-6, 7, 2):
				var hh: float = m.height(c.x + dx, c.y + dz)
				lo = minf(lo, hh); hi = maxf(hi, hh)
		print(c, " lo=", snappedf(lo,0.1), " hi=", snappedf(hi,0.1))
	quit()

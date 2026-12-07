extends SceneTree
## Laberintos cenitales de la Torre: comprueba sobre el mapa que cada uno se puede resolver
## y que exige la mecánica (no basta con caminar).
##   godot --headless --path godot -s ../tests/maze_test.gd
##
## Modelo (conservador): con el halo encendido se gastan COST de energía por casilla
## (12/s al máximo a 3 casillas/s). Las rejas `n` y los puentes `=` exigen el halo; los muros
## del Pasado `p` exigen tenerlo apagado, así que no se puede pasar de uno a otro sin una
## casilla normal en medio. Junto a un farol `L` la energía vuelve a 100.

const MAZES := ["res://levels/t2_lab_rejas.txt", "res://levels/t5_lab_puentes.txt", "res://levels/t8_lab_corazon.txt"]
const COST := 4
const HALO := "n="
var fails := 0
var g: PackedStringArray


func check(c: bool, m: String) -> void:
	print("%s %s" % ["PASS" if c else "FAIL", m])
	if not c:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func at(p: Vector2i) -> String:
	if p.y < 0 or p.y >= g.size() or p.x < 0 or p.x >= g[p.y].length():
		return "#"
	return g[p.y][p.x]


func find(ch: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in g.size():
		for x in g[y].length():
			if g[y][x] == ch:
				out.append(Vector2i(x, y))
	return out


func near_lamp(p: Vector2i) -> bool:
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if at(p + Vector2i(dx, dy)) == "L":
				return true
	return false


## Mejor energía con la que se llega a cada casilla.
func solve(start: Vector2i, energy := 100, halo := true, dark := true) -> Dictionary:
	var best := {start: energy}
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		# la casilla abierta con más energía primero
		var bi := 0
		for i in open.size():
			if best[open[i]] > best[open[bi]]:
				bi = i
		var cur: Vector2i = open[bi]
		open.remove_at(bi)
		var here := at(cur)
		for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = cur + d
			var ch := at(n)
			if ch == "#" or ch == "_":
				continue
			if HALO.contains(ch) and not halo:
				continue
			if ch == "p" and not dark:
				continue
			if (ch == "p" and HALO.contains(here)) or (HALO.contains(ch) and here == "p"):
				continue
			var e: int = best[cur] - (COST if HALO.contains(ch) else 0)
			if e < 0:
				continue
			if near_lamp(n):
				e = 100
			if e > best.get(n, -1):
				best[n] = e
				open.append(n)
	return best


func _run() -> void:
	var game = root.get_node("Game")
	for path in MAZES:
		print("== ", path)
		check(game.read_directives(path).get("modo", "") == "topdown", "es cenital")
		g = game.read_map(path)
		var s: Vector2i = find("S")[0]
		var goal: Vector2i = find("G")[0]
		var b := solve(s)
		check(b.has(goal), "meta alcanzable (energía al llegar: %s)" % str(b.get(goal)))
		var targets := find("o") + find("R")
		check(find("o").size() == 3 and find("R").size() == 1, "3 engranajes y 1 Eco perdido")
		for t in targets:
			check(b.has(t) and solve(t, b[t]).has(goal), "%s en %s alcanzable y de ahí a la meta" % [at(t), t])
		check(not solve(s, 100, false).has(goal), "sin el halo no se llega")
		var near := false
		for e in find("E"):
			for l in find("L") + [s]:
				near = near or absi(e.x - l.x) + absi(e.y - l.y) < 5
		check(not near, "ninguna sombra a menos de 5 casillas del inicio o de un farol")
		if not find("p").is_empty():
			check(not solve(s, 100, true, false).has(goal), "sin apagar la luz junto a los muros del Pasado no se llega")
		# Carga real del stage
		game.stage_key = ""
		game.goto_level(path)
		await create_timer(0.6).timeout
		var st = current_scene
		check(st != null and st.get("player") != null and st.gears_total == 3, "carga con 3 engranajes")
		check(st._eco.get("area") != null, "el Eco perdido se puede tocar")
		# Tocar el Eco lo rescata
		st.player.global_position = st._eco["holder"].position
		await create_timer(0.3).timeout
		check(st._eco["area"] == null, "tocar el Eco lo rescata")
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)

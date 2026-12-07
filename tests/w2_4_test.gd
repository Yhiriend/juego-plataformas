extends SceneTree
## Mundo 2 · 4 "Las bodegas" (cenital): el agua `~` del Presente. Sin luz se gasta el aire y se va
## más despacio; el halo seca el agua y deja respirar; los muros del Pasado se cruzan a oscuras.
## Recorre el stage con un seguidor de caminos que maneja la luz como lo haría una jugadora:
## respira a tiempo (sin destellos), enciende ante las rejas y las sombras y apaga antes de un muro
## del Pasado (tomando aire antes si hace falta).
## godot --headless --path godot -s ../tests/w2_4_test.gd

const LEVEL := "res://levels/w2_4_bodegas.txt"
var fails := 0
var s
var light_frames := 0      # frames seguidos con el botón pulsado
var tap_frames := 0        # destello en curso
var flashes := 0
var min_energy := 100.0
var min_breath := 99.0


func check(c: bool, m: String) -> void:
	print("%s %s" % ["PASS" if c else "FAIL", m])
	if not c:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func wait_for(cond: Callable, seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		await physics_frame
		t += 1.0 / 60.0
	return cond.call()


func release_all() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down", "time"]:
		Input.action_release(a)
	light_frames = 0


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x), roundi(p.z))


func here() -> Vector2i:
	return cell_of(s.player.global_position)


func at(c: Vector2i) -> String:
	return s._cell(c.x, c.y)


func load_stage() -> void:
	root.get_node("Game").goto_level(LEVEL)
	await create_timer(0.6).timeout
	s = current_scene
	s.player.died.connect(func() -> void:
		print("  · muere en %s (aire %.2f, energía %.0f, halo %.2f)" % [here(), s.player.breath, s.player.energy, s.player.halo])
		for sh in s.shadows:
			print("    sombra en (%.2f, %.2f) aturdida %.2f" % [sh.global_position.x, sh.global_position.z, sh._stun]))


func teleport(c: Vector2i) -> void:
	s.player.respawn(Vector3(c.x, 0, c.y))
	await create_timer(0.1).timeout


## Camino más corto por casillas (los muros de época se consideran transitables).
func path_to(goal: Vector2i) -> Array:
	var start := here()
	var prev := {start: start}
	var q := [start]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == goal:
			break
		for d in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if at(n) == "#" or prev.has(n):
				continue
			prev[n] = c
			q.append(n)
	var out := []
	var c := goal
	while c != start:
		out.push_front(c)
		c = prev[c]
	return out


func set_light(on: bool) -> void:
	if tap_frames > 0:
		tap_frames -= 1
		if tap_frames == 0:
			Input.action_release("time")
		return
	# nunca soltar antes de 0,25 s (sería un destello)
	if on:
		Input.action_press("time")
		light_frames += 1
	elif light_frames == 0 or light_frames > 15:
		Input.action_release("time")
		light_frames = 0
	else:
		light_frames += 1


func steer(target: Vector2i, go: bool) -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)
	if not go:
		return
	var p: Vector3 = s.player.global_position
	var dx := target.x - p.x
	var dz := target.y - p.z
	if dx > 0.08:
		Input.action_press("move_right")
	elif dx < -0.08:
		Input.action_press("move_left")
	if dz > 0.08:
		Input.action_press("move_down")
	elif dz < -0.08:
		Input.action_press("move_up")


func shadow_near(r: float) -> bool:
	for sh in s.shadows:
		if sh._stun > 0.3:
			continue
		var v: Vector3 = sh.global_position - s.player.global_position
		if Vector2(v.x, v.z).length() < r:
			return true
	return false


## Sigue el camino hasta `goal`. Devuelve false si muere o se atasca.
func go(goal: Vector2i, seconds := 30.0) -> bool:
	var path := path_to(goal)
	var i := 0
	var mode := "walk"       # walk | breathe | settle (esperar a que el halo se apague)
	var d0: int = s.deaths
	var t := 0.0
	while i < path.size() and t < seconds:
		if s.deaths != d0:
			release_all()
			return false
		var tp = s.player
		min_energy = minf(min_energy, tp.energy)
		if tp.submerged:
			min_breath = minf(min_breath, tp.breath)
		var cur := here()
		var target: Vector2i = path[i]
		if cur == target and Vector2(tp.global_position.x - target.x, tp.global_position.z - target.y).length() < 0.3:
			i += 1
			continue
		# ¿Qué viene?
		var p_ahead := false
		var n_ahead := false
		var water_ahead := false
		for k in range(i, mini(i + 3, path.size())):
			var ch := at(path[k])
			p_ahead = p_ahead or ch == "p"
			n_ahead = n_ahead or (ch == "n" and k < i + 2)
			water_ahead = water_ahead or ch == "~"
		var in_p := at(cur) == "p"
		var move := true
		var light := false
		match mode:
			"walk":
				if p_ahead and not in_p and water_ahead and tp.breath < 3.6:
					mode = "breathe"
				elif not p_ahead and tp.submerged and tp.breath < 1.6:
					mode = "breathe"
				elif not p_ahead and n_ahead:
					light = true
				elif p_ahead and tp.halo > 0.05 and at(path[i]) == "p":
					move = false   # esperar a que se apague el halo antes de entrar al muro
			"breathe":
				light = true
				move = false
				if tp.breath >= BREATH_FULL:
					mode = "settle" if p_ahead else "walk"
			"settle":
				move = false
				if tp.halo <= 0.05:
					mode = "walk"
		# Sombra encima y sin luz: destello
		if tap_frames == 0 and shadow_near(1.6) and tp.energy >= 20.0 and tp._flash_cd <= 0.0:
			if light_frames > 0:
				Input.action_release("time")   # soltar la luz para poder dar el toque
				light_frames = 0
			else:
				Input.action_press("time")
				tap_frames = 3
				flashes += 1
		else:
			set_light(light)
		steer(target, move)
		await physics_frame
		t += 1.0 / 60.0
	release_all()
	return i >= path.size()


const BREATH_FULL := 3.95


func _run() -> void:
	root.get_node("Game").stage_key = ""

	# --- Reglas del agua ---
	await load_stage()
	check(s._water_cells.size() > 50, "bodegas inundadas (%d casillas de agua)" % s._water_cells.size())
	await teleport(Vector2i(10, 1))
	await create_timer(0.3).timeout
	check(s.player.submerged and s.player.breath < 4.0, "en el agua y a oscuras se gasta el aire (%.2f)" % s.player.breath)
	Input.action_press("time")
	await create_timer(1.0).timeout
	check(not s.player.submerged and s.player.breath > 3.9, "con el halo se respira (%.2f)" % s.player.breath)
	var w = s._water_cells.filter(func(e) -> bool: return e["center"] == Vector3(10, 0, 1))[0]
	check(not w["mesh"].visible, "el halo seca el agua")
	Input.action_release("time")
	check(await wait_for(func() -> bool: return s.deaths == 1, 6.0), "sin luz, a los 4 s se ahoga")
	await load_stage()
	await teleport(Vector2i(11, 3))
	Input.action_press("time")
	await create_timer(0.4).timeout
	Input.action_press("move_left")
	await create_timer(1.0).timeout
	release_all()
	check(s.player.global_position.x > 10.4, "con luz el muro del Pasado no deja pasar (x %.2f)" % s.player.global_position.x)
	await create_timer(0.6).timeout
	Input.action_press("move_left")
	await create_timer(1.0).timeout
	release_all()
	check(s.player.global_position.x < 9.8, "a oscuras sí (x %.2f)" % s.player.global_position.x)

	# --- Recorrido completo ---
	await load_stage()
	min_energy = 100.0
	min_breath = 99.0
	check(await go(Vector2i(12, 1)), "sala 1: el pasillo inundado")
	check(await go(Vector2i(5, 3)) and s.gears == 1, "engranaje 1 tras el muro del Pasado (%d)" % s.gears)
	check(await go(Vector2i(28, 3)), "farol de la sala 2 (energía mín. %.0f, aire mín. %.2f)" % [min_energy, min_breath])
	min_energy = 100.0
	check(await go(Vector2i(17, 9)) and s.gears == 2, "engranaje 2 junto a la sombra (%d)" % s.gears)
	check(await go(Vector2i(1, 8)), "farol de la sala 3 (energía mín. %.0f, aire mín. %.2f)" % [min_energy, min_breath])
	check(await go(Vector2i(3, 9)), "Eco tras la reja")
	check(s._eco.get("area") == null, "rescata al Eco")
	check(await go(Vector2i(1, 8)), "vuelve al farol (energía mín. %.0f)" % min_energy)
	min_energy = 100.0
	check(await go(Vector2i(15, 12)), "farol a mitad del pasillo de agua (energía mín. %.0f)" % min_energy)
	min_energy = 100.0
	check(await go(Vector2i(14, 14)) and s.gears == 3, "engranaje 3 al fondo del pasillo de la sombra (%d)" % s.gears)
	check(await go(Vector2i(29, 15)) or s.finished, "llega a la meta (energía mín. %.0f, aire mín. %.2f, destellos %d)" % [min_energy, min_breath, flashes])
	check(await wait_for(func() -> bool: return s.finished, 2.0), "termina el stage")
	check(s.deaths == 0, "sin muertes (%d)" % s.deaths)

	print("W2-4: %d fallos" % fails)
	quit(1 if fails > 0 else 0)

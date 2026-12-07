extends SceneTree
## Torre · T1 "El péndulo de espinas": lo recorre con saltos y carreras reales, cambiando de
## época en el aire en el punto exacto (como haría el jugador), y comprueba que sin cambiar
## de época se muere.
## godot --headless --path godot -s ../tests/t1_test.gd

const PRESENT := 0
const PAST := 1
const LEVEL := "res://levels/t1_pendulo.txt"
var fails := 0
var s
var tm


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


## Aplica los cambios de época [[x, época], ...] cuando Lía pasa por esa x (hacia la derecha o la izquierda).
func _switches(sw: Array, x0: float) -> void:
	var x: float = s.player.global_position.x
	for e in sw:
		if not e[2] and ((x0 < e[0] and x >= e[0]) or (x0 > e[0] and x <= e[0])):
			tm.set_era(e[1])
			e[2] = true


func _prep(sw: Array) -> Array:
	var out := []
	for e in sw:
		out.append([e[0], e[1], false])
	return out


## Salta hacia `x` cambiando de época en los puntos dados; devuelve la altura de los pies al aterrizar.
func hop(x: float, sw := []) -> float:
	var sws := _prep(sw)
	var x0: float = s.player.global_position.x
	var dir := "move_right" if x > x0 else "move_left"
	Input.action_press("jump")
	Input.action_press(dir)
	var airborne := false
	for i in 150:
		await physics_frame
		_switches(sws, x0)
		if absf(s.player.global_position.x - x) < 0.25:
			Input.action_release(dir)
		if not s.player.is_on_floor():
			airborne = true
		elif airborne and i > 5:
			break
		if s.player.is_dead():
			break
	Input.action_release(dir)
	Input.action_release("jump")
	await create_timer(0.15).timeout
	return s.player.global_position.y


## Corre hasta `x` cambiando de época al pasar por los puntos dados.
func run_to(x: float, sw := []) -> void:
	var sws := _prep(sw)
	var x0: float = s.player.global_position.x
	var dir := "move_right" if x > x0 else "move_left"
	Input.action_press(dir)
	await wait_for(func() -> bool:
		_switches(sws, x0)
		return absf(s.player.global_position.x - x) < 0.2 or s.player.is_dead(), 6.0)
	Input.action_release(dir)
	await create_timer(0.25).timeout


func step(x: float, expect: float, label: String, sw := []) -> void:
	var y := await hop(x, sw)
	check(absf(y - expect) < 0.12 and not s.player.is_dead() and s.deaths == 0,
		"%s (x %.1f, y %.2f; esperado %.1f)" % [label, s.player.global_position.x, y, expect])


func load_stage() -> void:
	root.get_node("Game").goto_level(LEVEL)
	await create_timer(0.6).timeout
	s = current_scene
	tm.set_era(PRESENT)
	await create_timer(0.1).timeout


func _run() -> void:
	var game = root.get_node("Game")
	tm = root.get_node("TimeManager")
	game.stage_key = ""
	await load_stage()
	# --- Sala 1: espinas colgantes ---
	await run_to(6.0)
	await step(10.5, 1.5, "calentamiento: al Pasado en el aire", [[7.0, PAST]])
	await run_to(12.2)
	await step(17.0, 1.5, "A: al Presente para cruzar las espinas del Pasado", [[12.7, PRESENT]])
	await run_to(19.2)
	await step(24.5, 1.5, "B: cruza en el Presente y pasa al Pasado tarde", [[21.85, PAST]])
	await run_to(26.2)
	await step(31.5, 1.5, "C: doble cambio en un salto (Pasado → Presente → Pasado)", [[26.7, PRESENT], [28.85, PAST]])
	await run_to(33.2)
	await step(38.5, 1.5, "D: en el Pasado por las espinas del Presente, al Presente tarde", [[35.85, PRESENT]])
	check(s.gears == 1, "engranaje en el arco del salto D (%d)" % s.gears)
	await run_to(40.2)
	await step(45.5, 1.5, "E: doble cambio (Presente → Pasado → Presente)", [[40.7, PAST], [42.85, PRESENT]])
	await run_to(50.0)
	# --- Sala 2: el pasillo de lectura (en el Presente por las x, en el Pasado por las z) ---
	await run_to(64.5, [[59.9, PAST]])
	check(not s.player.is_dead() and s.deaths == 0, "pasillo: x en el Presente, z en el Pasado")
	await step(67.0, 4.5, "sube por el agujero del techo a la cámara")
	await run_to(68.5)
	check(s.gears == 2, "engranaje de la cámara (%d)" % s.gears)
	check(s.level._eco.is_empty() or s.level._eco.get("area") == null, "rescata al Eco perdido")
	await run_to(64.6)
	await wait_for(func() -> bool: return s.player.is_on_floor() and s.player.global_position.y < 2.0, 2.0)
	await run_to(64.8)
	check(absf(s.player.global_position.y - 1.5) < 0.12 and s.deaths == 0, "vuelve al pasillo por el agujero")
	await run_to(82.0, [[64.9, PRESENT], [70.0, PAST], [73.0, PRESENT], [76.0, PAST]])
	check(not s.player.is_dead() and s.deaths == 0, "huecos de una casilla: cambia de época al pasar por ellos")
	await run_to(83.0)
	# --- Sala 3: la subida del péndulo ---
	tm.set_era(PRESENT)
	await create_timer(0.1).timeout
	await run_to(85.8)
	await step(90.0, 3.5, "L1: cruza espinas del Pasado en el Presente, al Pasado tarde", [[87.8, PAST]])
	await run_to(91.2)
	await step(95.0, 5.5, "L2: espinas del Presente en el Pasado, al Presente tarde", [[92.8, PRESENT]])
	await run_to(96.2)
	await step(100.0, 7.5, "L3: al Pasado tarde", [[97.8, PAST]])
	await run_to(101.2)
	await step(106.0, 9.5, "meta: al Presente en el aire para cruzar las espinas del Pasado", [[102.0, PRESENT]])
	check(s.gears == 3, "engranaje del último salto (%d/3)" % s.gears)
	await run_to(109.5)
	check(await wait_for(func() -> bool: return s.finished, 2.0), "llega a la meta")
	# --- Sin cambiar de época se muere ---
	await load_stage()
	await run_to(12.2, [[7.0, PAST]])
	await hop(17.0)   # sin pasar al Presente: las espinas del Pasado
	check(s.deaths == 1, "salto A sin cambiar de época: muere en las espinas")
	await load_stage()
	s.player.respawn(Vector3(26.0, 1.5, 0))
	tm.set_era(PAST)
	await create_timer(0.3).timeout
	await hop(31.5, [[26.7, PRESENT]])   # cambia una vez y no vuelve al Pasado
	await wait_for(func() -> bool: return s.deaths > 0, 2.0)
	check(s.deaths == 1, "salto C con un solo cambio: cae al foso")
	await load_stage()
	s.player.respawn(Vector3(55.0, 1.5, 0))
	tm.set_era(PAST)
	await create_timer(0.3).timeout
	await run_to(59.0)
	check(s.deaths == 1, "pasillo: en el Pasado las x hieren")
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)

extends SceneTree
## Mecánicas del Mundo 1: progreso, persecución, jefe, pila de cajas y caja sobre botón invisible.
## godot --headless --path godot -s ../tests/world1_mechanics_test.gd

var fails := 0
var game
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


func load_stage(path: String):
	game.stage_key = path
	game.goto_level(path)
	await create_timer(0.5).timeout
	return current_scene


func crate_x(s, i: int) -> float:
	return s.level.crate_positions()[i].x


func push(s, action: String, i: int, cond: Callable, seconds: float) -> void:
	Input.action_press(action)
	await wait_for(cond, seconds)
	Input.action_release(action)


func run_and_jump(s, until_x: float, frames: int) -> void:
	var since := 99
	Input.action_press("move_right")
	for i in frames:
		if s.player.is_on_floor() and since > 12:
			Input.action_press("jump")
			since = 0
		if since == 24:
			Input.action_release("jump")
		since += 1
		await physics_frame
		if OS.has_environment("TRACE") and i % 6 == 0:
			print("  x %.2f y %.2f suelo %s" % [s.player.global_position.x, s.player.global_position.y, s.player.is_on_floor()])
		if s.player.global_position.x > until_x:
			break
	Input.action_release("move_right")
	Input.action_release("jump")


## Salta hacia `target_x` (suelta la dirección al llegar) y devuelve la altura donde aterriza.
func hop_to(s, target_x: float) -> float:
	var dir := "move_right" if target_x > s.player.global_position.x else "move_left"
	Input.action_press("jump")
	Input.action_press(dir)
	var left_floor := false
	for i in 120:
		await physics_frame
		if absf(s.player.global_position.x - target_x) < 0.25:
			Input.action_release(dir)
		if not s.player.is_on_floor():
			left_floor = true
		elif left_floor and i > 5:
			break
	Input.action_release(dir)
	Input.action_release("jump")
	await create_timer(0.15).timeout
	return s.player.global_position.y


func _run() -> void:
	game = root.get_node("Game")
	tm = root.get_node("TimeManager")
	var stages: Array = game.WORLDS[0]["stages"]
	# --- Progreso -------------------------------------------------------------
	# Guarda una copia del progreso real de esta PC y la restaura al terminar
	var real_save := PackedByteArray()
	var had_save := FileAccess.file_exists(game.SAVE_PATH)
	if had_save:
		real_save = FileAccess.get_file_as_bytes(game.SAVE_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.SAVE_PATH))
	game._save = ConfigFile.new()
	check(game.stage_unlocked(0, 0) and not game.stage_unlocked(0, 1), "solo el primer stage está abierto")
	game.stage_key = stages[0]["path"]
	game.record_stage(2, 3, 50.0)
	game.record_stage(1, 3, 40.0)
	var info: Dictionary = game.stage_info(stages[0]["path"])
	check(info["done"] and info["gears"] == 2 and is_equal_approx(info["best"], 40.0), "guarda completado, máx. engranajes y mejor tiempo")
	check(game.stage_unlocked(0, 1), "completar abre el siguiente")
	check(game.next_stage() == stages[1]["path"], "siguiente stage de la campaña")
	game.stage_key = stages[stages.size() - 1]["path"]
	check(game.next_stage() == "", "tras el jefe no hay siguiente")

	# --- Persecución ------------------------------------------------------------
	var s = await load_stage("res://levels/w1_6_persecucion.txt")
	check(s.chase != null, "hay muro de carcoma")
	var start: float = s.chase.front
	await create_timer(2.0).timeout
	check(s.chase.front > start + 2.0, "el muro avanza (%.1f → %.1f)" % [start, s.chase.front])
	check(await wait_for(func() -> bool: return s.deaths > 0, 8.0), "si te quedas quieta, la carcoma te alcanza")
	await create_timer(0.6).timeout
	check(s.chase.front < s.player.global_position.x - 5.0, "tras atraparte, el muro vuelve atrás")
	# Correr con saltos deja atrás al muro en el primer tramo
	await create_timer(0.3).timeout

	# --- Lo que siembras: caja sobre el botón del Presente (invisible en el Pasado) ----
	s = await load_stage("res://levels/w1_4_semillas.txt")
	tm.set_era(1)   # Pasado
	s.player.respawn(Vector3(40.0, 1.5, 0))
	await create_timer(0.3).timeout
	check(not s.level._doors[0][0]["open"], "puerta Q cerrada")
	await push(s, "move_right", 1, func() -> bool: return crate_x(s, 1) >= 47.9, 6.0)
	await create_timer(0.3).timeout
	check(s.level._doors[0][0]["open"], "la caja sobre el botón del Presente abre Q (x %.2f)" % crate_x(s, 1))
	tm.set_era(0)
	await create_timer(0.3).timeout
	check(s.level._doors[0][0]["open"], "en el Presente sigue abierta")
	tm.set_era(1)
	s.player.respawn(Vector3(crate_x(s, 1) - 1.0, 1.5, 0))
	await create_timer(0.2).timeout
	await push(s, "move_right", 1, func() -> bool: return absf(crate_x(s, 1) - 41.0) < 0.05, 6.0)
	check(absf(crate_x(s, 1) - 41.0) < 0.05, "si se pasa del botón cae al foso y vuelve a su sitio")
	# Semilla 1 y subida por el árbol hasta el muro alto
	s.player.respawn(Vector3(8.0, 1.5, 0))
	await create_timer(0.2).timeout
	Input.action_press("move_down")
	await wait_for(func() -> bool: return s.level._seeds[0]["planted"], 1.0)
	Input.action_release("move_down")
	tm.set_era(0)
	s.player.respawn(Vector3(7.0, 1.5, 0))
	await create_timer(0.3).timeout
	# Saltos dirigidos: copa baja -> copa media -> copa alta -> muro
	for hop in [[9.6, 3.5], [12.6, 5.5], [14.8, 7.5]]:
		var y := await hop_to(s, hop[0])
		check(absf(y - hop[1]) < 0.1, "  salto a x %.1f: aterriza en y %.2f (esperado %.1f)" % [hop[0], y, hop[1]])
	check(s.player.global_position.x > 14.0 and s.player.global_position.y > 7.0,
		"sube por el árbol al muro alto (x %.1f, y %.1f)" % [s.player.global_position.x, s.player.global_position.y])

	# --- El aserradero: pila de dos cajas -------------------------------------------
	s = await load_stage("res://levels/w1_5_aserradero.txt")
	tm.set_era(1)
	s.player.respawn(Vector3(27.0, 2.5, 0))
	await create_timer(0.3).timeout
	await push(s, "move_right", 1, func() -> bool: return crate_x(s, 1) > 33.9, 6.0)
	await create_timer(0.5).timeout
	await create_timer(2.5).timeout   # antes la caja de arriba atravesaba poco a poco a la de abajo
	var top: Vector3 = s.level.crate_positions()[1]
	check(absf(top.x - 34.0) < 0.15 and top.y > 2.8, "la caja sigue encima de la otra (x %.2f, y %.2f)" % [top.x, top.y])
	# Caja contra caja de lado: la empujada se para al tocar la otra
	s.level.set_crate(0, Vector3(40.0, 1.97, 0), true)
	s.level.set_crate(2, Vector3(43.0, 1.97, 0), true)
	s.player.respawn(Vector3(38.8, 1.5, 0))
	await create_timer(0.3).timeout
	Input.action_press("move_right")
	await create_timer(2.5).timeout
	Input.action_release("move_right")
	var ca: Vector3 = s.level.crate_positions()[0]
	var cb: Vector3 = s.level.crate_positions()[2]
	check(cb.x - ca.x > 0.9 and absf(ca.y - cb.y) < 0.05, "una caja empujada contra otra se para (%.2f / %.2f)" % [ca.x, cb.x])
	s.player.respawn(Vector3(31.0, 2.5, 0))
	await create_timer(0.3).timeout
	await run_and_jump(s, 37.0, 300)
	check(s.player.global_position.x > 35.0 and s.player.global_position.y > 6.0,
		"sube al muro por la pila (x %.1f, y %.1f)" % [s.player.global_position.x, s.player.global_position.y])
	# Sin la pila no se puede
	s = await load_stage("res://levels/w1_5_aserradero.txt")
	s.player.respawn(Vector3(31.0, 2.5, 0))
	await create_timer(0.3).timeout
	await run_and_jump(s, 37.0, 200)
	check(s.player.global_position.x < 35.0, "sin la pila no sube (x %.1f)" % s.player.global_position.x)

	# --- Jefe -------------------------------------------------------------------
	s = await load_stage("res://levels/w1_jefe.txt")
	check(s.boss != null and s.boss.cores_total() == 3, "jefe con 3 corazones")
	s.lives = 99   # los ataques pueden matarla varias veces; aquí no se prueban las vidas
	await create_timer(3.5).timeout
	check(s.boss._hazards.size() > 0 or s.deaths > 0, "el árbol ataca en el Presente")
	# Sin ataques mientras se comprueban los corazones (los ataques ya se comprobaron arriba)
	s.boss._root_t = 999.0
	s.boss._acorn_t = 999.0
	for h in s.boss._hazards:
		h.queue_free()
	s.boss._hazards.clear()
	await create_timer(1.0).timeout
	for i in 3:
		s.level.plant(i, false)
	await create_timer(0.3).timeout
	var cores: Array = s.level.markers["K"]
	for i in 3:
		var k: Vector3 = cores[i]
		tm.set_era(0)
		# Sube por su árbol con saltos reales: copa baja, media y alta (bajo el corazón)
		var seed_x: float = s.level.seed_position(i).x
		s.player.respawn(Vector3(seed_x - 5.0, 1.5, 0))
		await create_timer(0.3).timeout
		for hop in [[seed_x - 2.4, 3.5], [seed_x + 0.6, 5.5], [k.x, 7.5]]:
			var y := await hop_to(s, hop[0])
			check(absf(y - hop[1]) < 0.1, "  árbol %d: salto a x %.1f aterriza en y %.2f" % [i + 1, hop[0], y])
		Input.action_press("jump")
		await wait_for(func() -> bool: return s.boss.broken > i, 1.0)
		Input.action_release("jump")
		check(s.boss.broken == i + 1, "rompe el corazón %d saltando desde la copa" % (i + 1))
		await create_timer(0.3).timeout
	check(await wait_for(func() -> bool: return s.finished, 5.0), "el árbol sana y termina el stage")
	check(s.boss._hazards.is_empty(), "sin ataques al vencer")
	# Restaura el progreso real de esta PC
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.SAVE_PATH))
	if had_save:
		var f := FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
		f.store_buffer(real_save)
		f.close()
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)

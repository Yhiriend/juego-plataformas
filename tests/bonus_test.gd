extends SceneTree
## Mundo bonus (Ruinas del Bromista): recorre cada tramo de los 5 stages con entradas reales.
## godot --headless --path godot -s ../tests/bonus_test.gd

var fails := 0
var game
var tm
var s   # stage actual

const P := 1   # Pasado
const N := 0   # Presente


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


func px() -> float:
	return s.player.global_position.x


## Altura de la superficie h (mapas de 15 filas: el suelo está en y 2.5).
func sy(h: float) -> float:
	return h + 2.5


func y_is(h: float) -> bool:
	return absf(s.player.global_position.y - sy(h)) < 0.12


func load_stage(path: String) -> void:
	game.play_stage(path)
	await create_timer(0.6).timeout
	s = current_scene
	s.lives = 99


func place(x: float, h: float, era := N) -> void:
	tm.set_era(era)
	s.player.respawn(Vector3(x, sy(h) + 0.05, 0))
	await create_timer(0.2).timeout


func walk_to(x: float, seconds := 4.0) -> void:
	var dir := "move_right" if x > px() else "move_left"
	Input.action_press(dir)
	var t := 0.0
	while t < seconds and absf(x - px()) > 0.3 and (x > px()) == (dir == "move_right"):
		await physics_frame
		t += 1.0 / 60.0
	Input.action_release(dir)
	await create_timer(0.1).timeout


## Salta hacia `x` (suelta la dirección al llegar). `air` cambia de época en el aire.
## `settle` = espera tras aterrizar (0 para encadenar saltos sobre suelos que se desmoronan).
func hop(x: float, air := -1, settle := 0.15) -> void:
	var dir := "move_right" if x > px() else "move_left"
	Input.action_press("jump")
	Input.action_press(dir)
	var left_floor := false
	for i in 120:
		await physics_frame
		if absf(px() - x) < 0.25:
			Input.action_release(dir)
		if i == 6 and air >= 0:
			tm.set_era(air)
		if OS.has_environment("TRACE") and i % 4 == 0:
			print("    salto→%.1f  x %.2f y %.2f suelo %s" % [x, px(), s.player.global_position.y, s.player.is_on_floor()])
		if not s.player.is_on_floor():
			left_floor = true
		elif left_floor and i > 5:
			break
	Input.action_release(dir)
	Input.action_release("jump")
	if settle > 0.0:
		await create_timer(settle).timeout
	else:
		await physics_frame


## Saltito: el botón solo se toca (el salto se corta al soltarlo).
func short_hop(x: float) -> void:
	Input.action_press("move_right")
	Input.action_press("jump")
	await create_timer(0.06).timeout
	Input.action_release("jump")
	var left_floor := false
	for i in 90:
		await physics_frame
		if px() >= x - 0.3:
			Input.action_release("move_right")
		if not s.player.is_on_floor():
			left_floor = true
		elif left_floor:
			break
	Input.action_release("move_right")
	await create_timer(0.15).timeout


func jump_up() -> void:
	Input.action_press("jump")
	await create_timer(0.45).timeout
	Input.action_release("jump")
	await create_timer(0.5).timeout


## Trampas por posición (el constructor las guarda por filas del mapa, de arriba abajo).
func trap_at(list: Array, x: float) -> Dictionary:
	for t in list:
		var c: Vector3 = t["center"]
		if absf(c.x - x) < 0.6 + t.get("half", 0.0):
			return t
	push_error("no hay trampa en x %.1f" % x)
	return {}


func run_to(x: float, seconds := 4.0) -> void:
	Input.action_press("move_right")
	await wait_for(func() -> bool: return px() >= x or s.player.is_dead(), seconds)
	Input.action_release("move_right")


func _run() -> void:
	game = root.get_node("Game")
	tm = root.get_node("TimeManager")
	var real_save := PackedByteArray()
	var had_save := FileAccess.file_exists(game.SAVE_PATH)
	if had_save:
		real_save = FileAccess.get_file_as_bytes(game.SAVE_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.SAVE_PATH))
	game._save = ConfigFile.new()

	check(not game.world_unlocked(1), "el mundo bonus empieza cerrado")
	game.stage_key = "res://levels/w1_2_zarzas.txt"
	game.record_stage(0, 3, 60.0)
	check(game.world_unlocked(1) and game.stage_unlocked(1, 0) and not game.stage_unlocked(1, 1),
		"completar Zarzas abre el mundo bonus (solo su primer stage)")

	var only := OS.get_environment("ONLY")
	for st in ["b1", "b2", "b3", "b4", "b5"]:
		if only == "" or only == st:
			await call(st)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.SAVE_PATH))
	if had_save:
		var f := FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
		f.store_buffer(real_save)
		f.close()
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)


func b1() -> void:
	await load_stage("res://levels/b1_suelo.txt")
	check(s.lives == 99, "b1 carga")
	# Suelo falso sobre un hoyo poco profundo: se cae, pero sale
	await place(4.0, 0)
	await walk_to(9.0)
	check(s.player.global_position.y < sy(0) - 0.5, "b1: el suelo falso se atraviesa (y %.2f)" % s.player.global_position.y)
	await hop(12.5)
	check(y_is(0) and px() > 11.0, "b1: del hoyo se sale saltando")
	# Se desmorona al pasar por encima, pero corriendo se cruza
	await place(14.0, 0)
	await run_to(22.0)
	check(y_is(0) and px() >= 21.9, "b1: los suelos que se desmoronan se cruzan corriendo")
	# Puente que se desmorona sobre pinchos
	var d: int = s.deaths
	await place(22.0, 0)
	await run_to(33.0)
	check(s.deaths == d and px() >= 32.9, "b1: el puente sobre los pinchos se cruza sin parar")
	# Piedra falsa: mata
	d = s.deaths
	await place(44.5, 0.3)
	check(await wait_for(func() -> bool: return s.deaths > d, 1.5), "b1: la piedra falsa sobre los pinchos mata")
	await create_timer(0.5).timeout
	# Camino bueno: por la piedra de arriba
	d = s.deaths
	await place(36.0, 0)
	await walk_to(37.1)
	await hop(40.6)
	await hop(44.6)
	check(y_is(2), "b1: piedra de arriba (y %.2f)" % s.player.global_position.y)
	await hop(48.6)
	await hop(52.4, -1, 0.0)
	await hop(56.6)
	check(s.deaths == d and px() > 55.5 and y_is(0), "b1: cruza el foso eligiendo bien las piedras (x %.1f)" % px())
	# Escalera que se desmorona: hay que encadenar los saltos
	await place(59.0, 0)
	await walk_to(60.6)
	await hop(62.0, -1, 0.0)
	await hop(65.0, -1, 0.0)
	await hop(68.0, -1, 0.0)
	await hop(71.6)
	check(y_is(8), "b1: sube por la escalera que se desmorona (x %.1f, y %.2f)" % [px(), s.player.global_position.y])
	var g: int = s.gears
	await walk_to(75.0)
	await jump_up()
	check(s.gears > g, "b1: engranaje sobre la repisa final")
	# Eco detrás de la pared falsa
	await place(84.0, 0)
	await walk_to(88.0)
	check(game.eco_rescued("res://levels/b1_suelo.txt"), "b1: Eco detrás de la pared falsa")
	await place(75.0, 8)
	await walk_to(79.0)
	check(await wait_for(func() -> bool: return s.finished, 1.0), "b1: llega a la meta")


func b2() -> void:
	await load_stage("res://levels/b2_escondido.txt")
	# El techo escondido corta el salto sobre el foso
	var d: int = s.deaths
	await place(7.0, 0)
	Input.action_press("move_right")   # corriendo, sin soltar: como lo haría un jugador
	await wait_for(func() -> bool: return px() >= 9.2, 1.0)
	await hop(14.0)
	check(trap_at(s.level.traps._hidden, 10)["revealed"] or trap_at(s.level.traps._hidden, 11)["revealed"],
		"b2: el salto choca con un techo escondido")
	check(await wait_for(func() -> bool: return s.deaths > d, 1.5), "b2: y cae a los pinchos")
	await create_timer(0.5).timeout
	# El Pasado lo delata: hay un puente a ras de suelo; andando no se choca
	d = s.deaths
	await place(9.0, 0, P)
	await walk_to(14.0)
	check(s.deaths == d and px() > 13.5 and y_is(0), "b2: cruza andando por el puente del Pasado (x %.1f)" % px())
	# Escalera de bloques escondidos: descubrirlos desde abajo, en sitios concretos
	await place(19.0, 0)
	await walk_to(20.0)
	await jump_up()
	await walk_to(23.0)
	await jump_up()
	await walk_to(24.0)
	await hop(25.8)
	check(y_is(2), "b2: sube a la piedra")
	await jump_up()
	var hid: Array = s.level.traps._hidden
	check(trap_at(hid, 20)["revealed"] and trap_at(hid, 23)["revealed"] and trap_at(hid, 26)["revealed"], "b2: descubre los tres bloques de la escalera")
	await place(17.0, 1)
	await hop(20.0)
	await hop(23.0)
	await hop(26.0)
	await hop(29.6)
	check(y_is(9), "b2: sube por la escalera hasta la repisa (x %.1f, y %.2f)" % [px(), s.player.global_position.y])
	var g: int = s.gears
	await walk_to(36.0)
	await jump_up()
	check(s.gears > g, "b2: engranaje sobre la repisa")
	# Eco: bloque escondido junto al inicio
	await place(4.0, 0)
	await jump_up()
	check(trap_at(hid, 4)["revealed"], "b2: bloque escondido del Eco")
	await place(1.0, 1)
	await hop(4.0)
	await hop(7.6)
	check(game.eco_rescued("res://levels/b2_escondido.txt"), "b2: Eco")
	# Final: foso de 3 y meta
	await place(42.0, 0)
	await walk_to(43.1)
	await hop(47.6)
	await walk_to(52.0)
	check(await wait_for(func() -> bool: return s.finished, 1.0), "b2: llega a la meta")


func b3() -> void:
	await load_stage("res://levels/b3_pinchos.txt")
	var sp: Array = s.level.traps._spikes
	# Corriendo sin mirar: mueren
	var d: int = s.deaths
	await place(6.0, 0)
	await run_to(13.0)
	check(s.deaths > d, "b3: los pinchos salen al pasar")
	await create_timer(0.8).timeout
	s.level.reset_traps()
	# Provocar, retroceder, esperar y cruzar
	d = s.deaths
	await place(6.0, 0)
	await walk_to(8.6)
	await walk_to(7.0)
	await wait_for(func() -> bool: return trap_at(sp, 10.5)["state"] == "rearm", 2.5)
	await run_to(13.0)
	check(s.deaths == d and px() >= 12.9, "b3: provocados y escondidos, se cruzan")
	# Dos grupos: uno a uno
	await place(15.0, 0)
	await walk_to(18.6)
	await walk_to(17.3)
	await wait_for(func() -> bool: return trap_at(sp, 21)["state"] == "rearm", 2.5)
	await run_to(24.3)
	await walk_to(25.6)
	await walk_to(24.3)
	await wait_for(func() -> bool: return trap_at(sp, 28)["state"] == "rearm", 2.5)
	await run_to(31.0)
	check(s.deaths == d and px() >= 30.9, "b3: dos grupos, provocados por separado")
	# Grupo largo: se salta por encima
	await place(31.0, 0)
	Input.action_press("move_right")
	await wait_for(func() -> bool: return px() >= 33.9, 2.0)
	await hop(40.6)
	check(s.deaths == d and px() > 39.0, "b3: los pinchos largos se saltan (x %.1f)" % px())
	# Puente del Pasado por encima de los pinchos (en el Pasado no saltan)
	await place(43.0, 0, P)
	await walk_to(44.6)
	await hop(46.6)
	check(y_is(2), "b3: sube al puente del Pasado")
	await walk_to(50.0)
	check(s.deaths == d, "b3: por el puente del Pasado no le alcanzan")
	await hop(52.6)
	check(game.eco_rescued("res://levels/b3_pinchos.txt"), "b3: Eco sobre la repisa del Pasado")
	await place(56.0, 0)
	await walk_to(64.0)
	check(await wait_for(func() -> bool: return s.finished, 1.0), "b3: llega a la meta")


func b4() -> void:
	await load_stage("res://levels/b4_arriba.txt")
	var drops: Array = s.level.traps._drops
	# Quieta debajo: aplasta
	var d: int = s.deaths
	await place(10.0, 0)
	check(await wait_for(func() -> bool: return s.deaths > d, 1.5), "b4: el bloque cae y aplasta si te quedas debajo")
	await create_timer(0.5).timeout
	# Corriendo, cae detrás
	await load_stage("res://levels/b4_arriba.txt")
	drops = s.level.traps._drops
	d = s.deaths
	await place(5.0, 0)
	await run_to(16.0)
	check(s.deaths == d and trap_at(drops, 10)["state"] == "landed", "b4: corriendo, el bloque cae detrás")
	# Hacerlo caer sobre el botón: abre la puerta para siempre
	await run_to(22.0)
	await create_timer(0.8).timeout
	check(trap_at(drops, 18)["state"] == "landed" and s.level._doors[0][0]["open"], "b4: el bloque caído pisa el botón y abre la puerta")
	await run_to(27.0)
	check(px() >= 26.9, "b4: cruza la puerta")
	# Foso: provocar la losa, retroceder y usarla de puente
	d = s.deaths
	await walk_to(29.4)
	await walk_to(26.5)
	await wait_for(func() -> bool: return trap_at(drops, 31.5)["state"] == "landed", 3.0)
	check(s.deaths == d and trap_at(drops, 31.5)["state"] == "landed", "b4: la losa cae al foso sin aplastarla")
	await walk_to(33.3)
	await hop(36.6)
	check(s.deaths == d and px() > 36.0 and y_is(0), "b4: cruza el foso por la losa (x %.1f)" % px())
	# Pasillo de bloques: corriendo sin saltar
	await run_to(53.0)
	check(s.deaths == d and px() >= 52.9, "b4: pasillo de bloques que caen, corriendo")
	# Eco: Pasado y Presente
	await place(54.0, 0, P)
	await hop(56.6)
	await hop(59.6, N)
	check(game.eco_rescued("res://levels/b4_arriba.txt"), "b4: Eco")
	await place(62.0, 0)
	await walk_to(64.0)
	check(await wait_for(func() -> bool: return s.finished, 1.0), "b4: llega a la meta")


func b5() -> void:
	await load_stage("res://levels/b5_broma.txt")
	var tr = s.level.traps
	# Eco: descubrir el bloque y subir desde la caja
	await place(9.0, 0)
	await jump_up()
	check(trap_at(tr._hidden, 9)["revealed"], "b5: bloque escondido del Eco")
	await place(6.0, 1)
	await hop(9.0)
	check(game.eco_rescued("res://levels/b5_broma.txt"), "b5: Eco (desde la caja)")
	# Caja al botón (en el Pasado), sin pasarse al suelo falso
	await place(4.0, 0, P)
	Input.action_press("move_right")
	await wait_for(func() -> bool: return s.level.crate_positions()[0].x >= 11.95, 6.0)
	Input.action_release("move_right")
	await create_timer(0.4).timeout
	check(absf(s.level.crate_positions()[0].x - 12.0) < 0.15 and s.level._doors[0][0]["open"], "b5: la caja en el botón abre Q")
	await place(13.0, 1, N)   # encima de la caja
	await hop(16.5)
	await walk_to(20.0)
	check(px() > 19.5, "b5: salta el suelo falso y cruza la puerta")
	# Escalera: bloque escondido + suelo que se desmorona
	await walk_to(22.2)
	await hop(25.0)
	await walk_to(26.0)
	await jump_up()
	check(trap_at(tr._hidden, 26)["revealed"], "b5: descubre el bloque escondido de la escalera")
	await walk_to(24.0)
	await hop(22.3)
	await hop(23.0)
	await hop(26.0, -1, 0.0)
	await hop(29.0, -1, 0.0)
	await hop(32.6)
	check(y_is(7), "b5: sube a la repisa (x %.1f, y %.2f)" % [px(), s.player.global_position.y])
	# Pinchos en la repisa
	var d: int = s.deaths
	await walk_to(35.6)
	await walk_to(34.0)
	await wait_for(func() -> bool: return trap_at(tr._spikes, 37.5)["state"] == "rearm", 2.5)
	await run_to(44.0)
	check(s.deaths == d and px() >= 43.9, "b5: pinchos de la repisa")
	# Losa sobre el foso
	await run_to(46.0)
	await create_timer(0.6).timeout
	await walk_to(48.6)
	await walk_to(46.0)
	await wait_for(func() -> bool: return trap_at(tr._drops, 50.5)["state"] == "landed", 3.0)
	await walk_to(52.3)
	await hop(55.6)
	check(s.deaths == d and px() > 55.0 and y_is(0), "b5: cruza el foso por la losa (x %.1f)" % px())
	# La meta que huye y la subida final
	await walk_to(64.0)
	check(await wait_for(func() -> bool: return s.level.goal_visible(), 3.0), "b5: la meta huye hasta arriba")
	await walk_to(70.6)
	await hop(72.0, P)
	await hop(75.0, N)
	await hop(78.0, -1, 0.0)
	await hop(81.6)
	check(y_is(8), "b5: sube a la repisa de la meta (x %.1f, y %.2f)" % [px(), s.player.global_position.y])
	await walk_to(86.6)
	await walk_to(85.0)
	await wait_for(func() -> bool: return trap_at(tr._spikes, 88.5)["state"] == "rearm", 2.5)
	await run_to(97.0)
	check(s.deaths == d, "b5: esquiva los pinchos y el bloque del final")
	check(await wait_for(func() -> bool: return s.finished, 1.0), "b5: llega a la meta")

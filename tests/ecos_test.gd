extends SceneTree
## Ecos perdidos: en cada stage del Mundo 1 se llega al Eco con saltos reales desde el camino,
## se guarda al tocarlo y, al volver a entrar, queda como contorno (sin poder tocarse otra vez).
## godot --headless --path godot -s ../tests/ecos_test.gd

var fails := 0
var game
var tm

# [mapa, col y fila del bloque donde aparece Lía, época al aparecer, saltos: [[x destino, época en el aire]...]]
# Tras los saltos camina hacia el Eco (está en la casilla del fondo de su repisa).
const P := 1   # Pasado
const N := 0   # Presente
const CASES := [
	["res://levels/w1_1_brote.txt", 39, 6, P, [[43.6, P]]],
	["res://levels/w1_2_zarzas.txt", 60, 2, N, [[64.6, N]]],
	# desde la copa 2 (Presente; la semilla ya plantada) a la repisa del Pasado
	["res://levels/w1_3_roble.txt", 5, 11, N, [[1.6, P]]],
	# nn (Presente) -> pp (Pasado) -> ggggg (Presente): cambia de época en el aire
	["res://levels/w1_3_madriguera_entrada.txt", 20, 9, N, [[22.6, P], [26.0, N]]],
	["res://levels/w1_4_semillas.txt", 15, 6, N, [[19.6, N]]],
	["res://levels/w1_5_aserradero.txt", 51, 8, N, [[55.6, N]]],
	["res://levels/w1_6_montacargas.txt", 12, 12, P, [[7.4, P]]],
	["res://levels/w1_6_persecucion.txt", 89, 8, N, [[93.6, N]]],
]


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
	game.play_stage(path)
	await create_timer(0.5).timeout
	return current_scene


func hop_to(s, target_x: float, air_era: int) -> void:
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
			if i == 8:
				tm.set_era(air_era)
		elif left_floor and i > 5:
			break
	Input.action_release(dir)
	Input.action_release("jump")
	await create_timer(0.2).timeout


func _run() -> void:
	game = root.get_node("Game")
	tm = root.get_node("TimeManager")
	var real_save := PackedByteArray()
	var had_save := FileAccess.file_exists(game.SAVE_PATH)
	if had_save:
		real_save = FileAccess.get_file_as_bytes(game.SAVE_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.SAVE_PATH))
	game._save = ConfigFile.new()

	var with_eco := 0
	for st in game.WORLDS[0]["stages"]:
		with_eco += int(game.stage_has_eco(st["path"]))
	check(with_eco == 8, "8 stages del Mundo 1 esconden un Eco (%d)" % with_eco)
	check(not game.stage_has_eco("res://levels/w1_jefe.txt"), "el jefe no tiene Eco")

	for c in CASES:
		var path: String = c[0]
		var name := path.get_file()
		var s = await load_stage(path)
		s.lives = 99
		if s.level._seeds.size() > 0:
			s.level.plant(0, false)
			await create_timer(0.2).timeout
		check(s.level.eco_pos != Vector3.INF, "%s: hay Eco" % name)
		var rows: int = game.read_map(path).size()
		tm.set_era(c[3])
		s.player.respawn(Vector3(c[1], rows - 1 - c[2] + 0.5, 0))
		await create_timer(0.3).timeout
		for h in c[4]:
			await hop_to(s, h[0], h[1])
		var to_eco := "move_right" if s.level.eco_pos.x > s.player.global_position.x else "move_left"
		Input.action_press(to_eco)
		await wait_for(func() -> bool: return game.eco_rescued(path), 0.6)
		Input.action_release(to_eco)
		var ok: bool = await wait_for(func() -> bool: return game.eco_rescued(path), 1.5)
		check(ok, "%s: llega al Eco saltando y se guarda (Lía en x %.1f, y %.1f; Eco en %s)" % [name,
			s.player.global_position.x, s.player.global_position.y, s.level.eco_pos])
		check(s.level._eco.is_empty(), "%s: el Eco desaparece al rescatarlo" % name)

	# Al volver a entrar, el Eco ya rescatado no se puede tocar otra vez
	var s2 = await load_stage("res://levels/w1_1_brote.txt")
	check(not s2.level._eco.is_empty() and s2.level._eco["area"] == null, "un Eco ya rescatado queda como contorno sin tocarse")
	check(not s2.level.rescue_eco(), "y no se rescata dos veces")
	# El Taller: un Eco por cada rescatado, y sitios vacíos para los que faltan
	var ec: Array = game.ecos_count()
	check(ec[0] == 8 and ec[1] == 13, "Ecos rescatados 8 de 13 (%d/%d)" % [ec[0], ec[1]])
	game.play_taller()
	await create_timer(0.6).timeout
	var hub = current_scene
	check(hub.level._figures.size() == 8, "en el Taller esperan los 8 Ecos rescatados (%d)" % hub.level._figures.size())
	check(hub.level.markers["H"].size() >= ec[1], "el Taller tiene sitio para todos los Ecos")
	# Los prototipos (sin clave de campaña) no guardan
	game.stage_key = ""
	game._save = ConfigFile.new()
	game.record_eco()
	check(game._save.get_sections().is_empty(), "fuera de la campaña no guarda Ecos")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.SAVE_PATH))
	if had_save:
		var f := FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
		f.store_buffer(real_save)
		f.close()
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)

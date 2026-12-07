extends SceneTree
## Trampas del mundo bonus, una a una, en un mapa de prueba.
## godot --headless --path godot -s ../tests/traps_test.gd

var fails := 0
var game
var tm

const MAP := """@titulo prueba de trampas
@vidas 99
#                                             #
#                                             #
#                                             #
#                       V                     #
#                                             #
#                                             #
#      h                                      #
#                                             #
# S          C   !!!    q   Q       X       G #
####vv###fff###################################
####  ###   ###################################
###############################################
"""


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


func place(s, x: float, y: float) -> void:
	s.player.respawn(Vector3(x, y, 0))
	await create_timer(0.15).timeout


func walk(s, dir: String, until: Callable, seconds: float) -> void:
	Input.action_press(dir)
	await wait_for(until, seconds)
	Input.action_release(dir)


func _run() -> void:
	game = root.get_node("Game")
	tm = root.get_node("TimeManager")
	var f := FileAccess.open("user://trampas_prueba.txt", FileAccess.WRITE)
	f.store_string(MAP)
	f.close()
	game.stage_key = ""
	game.goto_level("user://trampas_prueba.txt")
	await create_timer(0.6).timeout
	var s = current_scene
	var traps = s.level.traps
	check(s.lives == 99, "@vidas cambia las vidas del stage (%d)" % s.lives)
	check(traps.has_any(), "el mapa tiene trampas")
	tm.set_era(0)
	# Suelo: superficie en y 2.5 (fila del suelo = 9 de 12)

	# --- v: suelo que se desmorona ---
	await place(s, 4.0, 2.6)
	await create_timer(0.2).timeout
	check(s.player.global_position.y > 2.4, "v: aguanta un momento (y %.2f)" % s.player.global_position.y)
	await create_timer(0.6).timeout
	check(s.player.global_position.y < 2.0, "v: luego se cae (y %.2f)" % s.player.global_position.y)
	await place(s, 2.0, 2.6)
	check(await wait_for(func() -> bool: return traps._crumbles[0]["state"] == "idle", 4.0), "v: vuelve a los 3 s")

	# --- f: suelo falso ---
	await place(s, 10.0, 2.6)
	await create_timer(0.5).timeout
	check(s.player.global_position.y < 2.0, "f: se atraviesa (y %.2f)" % s.player.global_position.y)

	# --- h: bloque escondido ---
	await place(s, 7.0, 2.6)
	Input.action_press("jump")
	await create_timer(0.5).timeout
	Input.action_release("jump")
	var h: Dictionary = traps._hidden[0]
	check(h["revealed"], "h: aparece al golpearlo desde abajo")
	await create_timer(0.4).timeout
	await place(s, 7.0, 6.2)
	await create_timer(0.5).timeout
	check(absf(s.player.global_position.y - 5.5) < 0.1, "h: luego es sólido y sirve de escalón (y %.2f)" % s.player.global_position.y)

	# --- El Pasado delata las trampas ---
	tm.set_era(1)
	await create_timer(0.1).timeout
	var c0: Dictionary = traps._crumbles[0]
	var sp: Dictionary = traps._spikes[0]
	check(c0["ghost"].visible and traps._fakes[0]["ghost"].visible and not traps._fakes[0]["visual"].visible
		and sp["ghosts"][0].visible, "en el Pasado se ven las grietas, el suelo falso y los pinchos")
	check(traps._drops[0]["ghost"] != null and traps._drops[0]["ghost"].visible, "en el Pasado se ve por dónde cae el bloque")
	tm.set_era(0)
	await create_timer(0.1).timeout
	check(not c0["ghost"].visible and traps._fakes[0]["visual"].visible and not sp["ghosts"][0].visible,
		"en el Presente parecen inocentes")

	# --- !: pinchos que saltan ---
	var deaths: int = s.deaths
	await place(s, 13.0, 2.6)
	await walk(s, "move_right", func() -> bool: return s.deaths > deaths or s.player.global_position.x > 21.0, 2.0)
	check(s.deaths > deaths, "!: salen al pasar y matan")
	await create_timer(0.8).timeout
	traps.reset()
	deaths = s.deaths
	await place(s, 15.6, 2.6)   # a menos de 1,2 del borde: los provoca
	await walk(s, "move_left", func() -> bool: return s.player.global_position.x < 14.0, 1.0)
	check(sp["state"] == "up" or sp["state"] == "delay", "!: se pueden provocar desde fuera")
	await wait_for(func() -> bool: return sp["state"] == "rearm", 2.0)
	await walk(s, "move_right", func() -> bool: return s.player.global_position.x > 21.0 or s.deaths > deaths, 1.5)
	check(s.deaths == deaths and s.player.global_position.x > 21.0, "!: provocados y escondidos, se cruzan a tiempo (x %.1f)" % s.player.global_position.x)

	# --- V: bloque que cae ---
	check(not s.level._doors[0][0]["open"], "V: la puerta Q empieza cerrada")
	deaths = s.deaths
	await place(s, 24.0, 2.6)
	check(await wait_for(func() -> bool: return s.deaths > deaths, 2.0), "V: cae al pasar debajo y aplasta")
	await create_timer(0.6).timeout
	var d: Dictionary = traps._drops[0]
	check(d["state"] == "landed" and absf(d["body"].position.y - 3.0) < 0.05, "V: se queda en el suelo (y %.2f)" % d["body"].position.y)
	check(s.level._doors[0][0]["open"], "V: caído sobre el botón q, abre la puerta Q")
	await place(s, 22.5, 2.6)
	Input.action_press("move_right")
	Input.action_press("jump")
	await wait_for(func() -> bool: return s.player.global_position.x > 23.8, 1.0)
	Input.action_release("move_right")
	await create_timer(0.3).timeout
	Input.action_release("jump")
	await create_timer(0.4).timeout
	check(s.player.global_position.y > 3.4, "V: caído sirve de escalón (y %.2f)" % s.player.global_position.y)

	# --- X: meta que huye ---
	check(not s.level.goal_visible(), "X: la meta G no se ve al principio")
	await place(s, 30.0, 2.6)
	await walk(s, "move_right", func() -> bool: return traps.fake_goal_state() != "wait", 2.0)
	check(traps.fake_goal_state() == "flying", "X: al acercarse sale volando")
	await wait_for(func() -> bool: return s.level.goal_visible(), 2.0)
	check(s.level.goal_visible(), "X: al llegar, aparece la meta de verdad")
	await walk(s, "move_right", func() -> bool: return s.finished, 3.0)
	check(s.finished, "y la meta de verdad termina el stage")

	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)

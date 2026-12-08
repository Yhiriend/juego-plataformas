extends SceneTree
## Mundo 3 · 5 "La sala de máquinas" (cenital con ecos): el botón graba un eco que pisa botones
## y sostiene rejas. Recorre la solución con los controles.
## godot --headless --path godot -s ../tests/w3_5_test.gd

const LEVEL := "res://levels/w3_5_maquinas.txt"
var fails := 0
var s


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


func pos() -> Vector2:
	var p: Vector3 = s.player.global_position
	return Vector2(p.x, p.z)


func stop() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)


## Camina por los puntos (x, z) en orden. false si no llega a alguno a tiempo.
func go(points: Array, seconds := 6.0) -> bool:
	for pt in points:
		var target := Vector2(pt[0], pt[1])
		var t := 0.0
		while (target - pos()).length() > 0.1:
			if t > seconds:
				stop()
				return false
			var v := (target - pos()).normalized()
			stop()
			if v.x > 0.01:
				Input.action_press("move_right", v.x)
			elif v.x < -0.01:
				Input.action_press("move_left", -v.x)
			if v.y > 0.01:
				Input.action_press("move_down", v.y)
			elif v.y < -0.01:
				Input.action_press("move_up", -v.y)
			await physics_frame
			t += 1.0 / 60.0
	stop()
	await create_timer(0.1).timeout
	return true


## Graba un eco: mantiene ⌛, hace `what` y suelta.
func record(what: Callable) -> void:
	Input.action_press("time")
	await create_timer(0.35).timeout
	await what.call()
	Input.action_release("time")
	await create_timer(0.1).timeout


func gate(x: int, z: int) -> Dictionary:
	for ch in s._gates:
		for g in ch:
			if int(g["c"].x) == x and int(g["c"].z) == z:
				return g
	return {}


func open_at(x: int, z: int) -> bool:
	return gate(x, z).get("open", false)


func _run() -> void:
	root.get_node("Game").stage_key = ""
	root.get_node("Game").goto_level(LEVEL)
	await create_timer(0.8).timeout
	s = current_scene
	s.player.died.connect(func() -> void: print("  · muere en ", pos(), " t ", Time.get_ticks_msec()))
	check(s.has_method("gate_open") and s.echoes, "stage cenital con ecos")
	check(s._plates.size() == 5 and s.gears_total == 3, "5 botones y 3 engranajes (%d, %d)" % [s._plates.size(), s.gears_total])

	# --- Sala 1 ---
	Input.action_press("time")
	await create_timer(0.5).timeout
	check(s.player.halo == 0.0 and s.player.recording, "el botón graba (sin halo)")
	Input.action_release("time")
	await create_timer(0.1).timeout
	check(s.echo != null, "al soltar aparece el eco")
	check(await go([[10, 6], [10, 2], [2, 2]]), "rodea el tabique hasta el botón q")
	check(open_at(12, 6), "pisando q, la reja Q se abre")
	await go([[10, 2], [10, 6], [11.4, 6]])
	await go([[13, 6]], 1.0)
	check(pos().x < 11.7, "sola, la reja Q se cierra antes de llegar (x %.2f)" % pos().x)
	await go([[10, 6], [10, 2], [2, 2]])
	await record(func() -> void: await create_timer(0.8).timeout)
	await go([[10, 2], [10, 6], [9, 7.5], [9, 10], [10, 11]])
	check(s.gears == 1, "engranaje 1 tras la reja del armario")
	check(await go([[9, 10], [9, 7.5], [11, 6], [14, 6]]), "con el eco en q cruza la reja Q")

	# --- Sala 2 ---
	await go([[14, 11]])
	await record(func() -> void:
		await create_timer(1.6).timeout
		await go([[15, 11]])
		await create_timer(2.2).timeout)
	await go([[15, 9], [18.2, 6]])
	check(await wait_for(func() -> bool: return open_at(19, 6), 7.0), "el eco en q abre la primera reja")
	await go([[21, 6]])
	check(pos().x > 20.5, "cruza la primera reja (x %.2f)" % pos().x)
	await go([[20, 5], [20, 1], [22, 1], [20, 1], [20, 5], [25.2, 6]])
	check(s.gears == 2, "engranaje 2 tras el tabique")
	check(await wait_for(func() -> bool: return open_at(26, 6), 7.0), "el mismo eco, ya en w, abre la segunda")
	await go([[28, 6]])
	check(pos().x > 27.5, "cruza la segunda reja (x %.2f)" % pos().x)

	# --- Sala 3 ---
	check(await go([[29, 2]]), "llega al botón w del armario")
	s.echo.queue_free()   # el eco de la sala 2 (en w) también abre el armario
	s.echo = null
	await go([[32.2, 2]])
	await create_timer(0.6).timeout
	await go([[34, 2]], 1.0)
	check(pos().x < 32.7, "sola, la reja del armario se cierra (x %.2f)" % pos().x)
	await go([[29, 2]])
	await record(func() -> void: await create_timer(0.8).timeout)
	check(open_at(33, 2), "eco viejo en w: el armario está abierto")
	await record(func() -> void:
		await create_timer(0.8).timeout
		check(open_at(33, 2), "mientras graba, el eco viejo sigue en w")
		await go([[38, 2]])
		await create_timer(0.4).timeout)
	check(s.echo.frames[0]["pos"].x < 30.0, "el eco nuevo empieza en w")
	await go([[40, 1], [34, 2]])
	check(s.gears == 3, "engranaje 3 dentro del armario")
	check(await wait_for(func() -> bool: return open_at(33, 2), 7.0), "el eco en w abre el armario")
	check(await go([[32, 2], [31, 5], [36, 9]]), "sale del armario mientras el eco está en w")
	check(await wait_for(func() -> bool: return open_at(36, 10), 7.0), "el eco en e abre las rejas E")
	await go([[36, 11], [37, 11]])
	check(s._eco["area"] == null, "Eco perdido rescatado")
	await go([[36, 11], [36, 9], [40, 8]])
	check(await wait_for(func() -> bool: return open_at(41, 8), 7.0), "la reja E del camino se abre")
	await go([[43, 8]])
	check(s.finished, "llega a la meta")
	check(s.deaths == 0, "sin muertes")
	print("FIN · fallos: %d" % fails)
	quit(1 if fails else 0)

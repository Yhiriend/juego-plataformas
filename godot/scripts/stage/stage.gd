extends Node3D
## Stage lateral: arma nivel, jugador, cámara, ambiente por época, ecos, vidas,
## HUD y controles táctiles.

const HUD := preload("res://scripts/ui/hud.gd")
const TouchControls := preload("res://scripts/ui/touch_controls.gd")

@export_file("*.txt") var level_path := "res://levels/w0_prototipo.txt"

# Paletas de ambiente por época
const SKY := {
	TimeManager.Era.PRESENT: Color(0.42, 0.52, 0.64),
	TimeManager.Era.PAST: Color(0.96, 0.74, 0.48),
}
const SUN := {
	TimeManager.Era.PRESENT: Color(0.85, 0.92, 1.0),
	TimeManager.Era.PAST: Color(1.0, 0.86, 0.62),
}
const BACKDROP := {
	TimeManager.Era.PRESENT: Color(0.62, 0.70, 0.80),
	TimeManager.Era.PAST: Color(1.0, 0.84, 0.66),
}
const LIVES := 3   # al morir con vidas, vuelve al checkpoint; sin vidas, el stage empieza de nuevo

var level: LevelBuilder
var player: Player
var camera: Camera3D
var env: Environment
var sun: DirectionalLight3D
var backdrop_mat: StandardMaterial3D
var hud: HUD
var touch: Control
var echo: Echo
var directives := {}
var coop := false               # cooperativo entre 2 teléfonos (ver core/net.gd)
var partner: RemotePlayer
var partner_echo: Echo
var _partner_last := Vector3.INF   # última posición conocida de la compañera
var _ping_pos := Vector3.ZERO      # última señal de la compañera (para la flecha del borde)
var _ping_t := 0.0                 # segundos que sigue visible la flecha
const PING_MARKER_TIME := 2.5

var checkpoint_pos: Vector3
var checkpoint_era: int = TimeManager.Era.PRESENT
var deaths := 0
var lives := LIVES
var gears := 0
var elapsed := 0.0
var finished := false
var _cam_focus := Vector3.ZERO
var _cam_locked := false
var chase: ChaseWall          # muro de la persecución (@persecucion)
var boss: Node3D              # jefe del mundo (@jefe)
var water: Water              # agua del Mundo 2 (@agua <presente> <pasado>)


func _ready() -> void:
	if Game.level_path != "":
		level_path = Game.level_path
	directives = Game.read_directives(level_path)
	lives = int(directives.get("vidas", LIVES))
	coop = Net.is_coop()
	var start_era: int = TimeManager.Era.PAST if directives.get("empieza", "") == "pasado" else TimeManager.Era.PRESENT
	TimeManager.set_era(Net.my_era() if coop else start_era)
	checkpoint_era = TimeManager.era
	_build_environment()

	level = LevelBuilder.new()
	add_child(level)
	level.build(level_path)
	level.gear_collected.connect(_on_gear)
	level.checkpoint_reached.connect(_on_checkpoint)
	level.goal_reached.connect(_on_goal)
	level.cave_entered.connect(_on_cave)
	level.eco_rescued.connect(_on_eco)
	if Game.stage_key != "" and Game.eco_rescued(Game.stage_key):
		level.mark_eco_rescued()

	_build_backdrop()

	player = Player.new()
	player.echoes_enabled = directives.has("ecos")
	player.coop = coop
	add_child(player)
	player.global_position = level.spawn
	player.died.connect(_on_player_died)
	player.echo_recorded.connect(_on_echo_recorded)
	level.player = player
	Sfx.listener = player
	level.allow_uproot = not coop and not directives.has("jefe")
	level.seed_uprooted.connect(func(index: int) -> void:
		_ring_fx(level.seed_position(index) + Vector3(0, 0.4, 0), Color(1.0, 0.7, 0.4))
		_flash_status("Brote arrancado: en el Presente ya no hay árbol", Color(1.0, 0.8, 0.55)))
	checkpoint_pos = level.spawn

	camera = Camera3D.new()
	camera.fov = 40.0
	add_child(camera)
	_cam_focus = level.spawn + Vector3(0, 1.5, 0)
	camera.current = true

	hud = HUD.new()
	add_child(hud)
	hud.gears_total = level.gears_total
	hud.set_title(directives.get("titulo", ""))
	var touch_layer := CanvasLayer.new()
	touch_layer.layer = 5
	add_child(touch_layer)
	touch = TouchControls.new()
	touch_layer.add_child(touch)

	TimeManager.era_changed.connect(_on_era_changed)
	_on_era_changed(TimeManager.era, false)
	if directives.has("persecucion") and not coop:
		chase = ChaseWall.new()
		add_child(chase)
		var args: PackedStringArray = str(directives["persecucion"]).split(" ", false)
		var spd := float(args[0]) if args.size() > 0 else 4.0
		chase.wave = args.size() > 1 and args[1] == "ola"
		chase.chain = args.size() > 1 and args[1] == "cadena"
		if args.size() > 1 and args[1] == "arriba":
			chase.setup_vertical(self, spd, level.spawn.y, level.max_x)
		else:
			chase.setup(self, spd, level.spawn.x, level.max_y)
	if directives.has("agua"):
		var lv: PackedStringArray = str(directives["agua"]).split(" ", false)
		var present := float(lv[0]) if lv.size() > 0 else -INF
		var past := float(lv[1]) if lv.size() > 1 else -INF
		water = Water.new()
		add_child(water)
		var lock_specs := []
		for i in 3:
			var key: String = "esclusa_" + "qwe"[i]
			if directives.has(key):
				var r: PackedStringArray = str(directives[key]).split(" ", false)
				lock_specs.append([int(r[0]), int(r[1]), i])
		water.setup(present, past, level.min_x, level.max_x, lock_specs, level)
		player.water_levels = [present, past]
		player.water = water
		level.tide.levels = [present, past]
		level.tide.water = water
		player.tide = level.tide
	if directives.get("jefe", "") == "arbol" and not coop:
		boss = AncestralTree.new()
		add_child(boss)
		boss.setup(self)
	elif directives.get("jefe", "") == "pendulo" and not coop:
		boss = PendulumAutomaton.new()
		add_child(boss)
		boss.setup(self)
	elif directives.get("jefe", "") == "leviatan" and not coop:
		boss = Leviathan.new()
		add_child(boss)
		boss.setup(self)
	elif directives.get("jefe", "") == "relojero" and not coop:
		boss = ClockMaster.new()
		add_child(boss)
		boss.setup(self)
	if directives.has("taller") and not coop:
		_build_taller()
	if coop:
		_setup_coop()
	hud.fade_in()


## Hub: los Ecos rescatados ocupan sus sitios; detrás, el Gran Reloj parado.
func _build_taller() -> void:
	var c: Array = Game.ecos_count()
	var slots: Array = level.markers.get("H", [])
	for i in mini(c[1], slots.size()):
		level.eco_figure(slots[i], i < c[0])
	hud.set_title("El Taller del Relojero · Ecos rescatados %d/%d" % [c[0], c[1]])
	var clock := Node3D.new()
	clock.position = Vector3(level.max_x * 0.5, 6.5, -3.0)
	add_child(clock)
	var face := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 3.0
	fm.bottom_radius = 3.0
	fm.height = 0.3
	face.mesh = fm
	face.rotation.x = deg_to_rad(90)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.93, 0.86, 0.7)
	face.material_override = mat
	clock.add_child(face)
	for i in 12:
		var tick := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.12, 0.45, 0.1)
		tick.mesh = tm
		var a := TAU * i / 12.0
		tick.position = Vector3(sin(a) * 2.5, cos(a) * 2.5, 0.2)
		tick.rotation.z = -a
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = Color(0.25, 0.2, 0.18)
		tick.material_override = tmat
		clock.add_child(tick)
	# Una manecilla por cada Eco rescatado: el reloj "despierta" a medida que vuelven
	var frac: float = float(c[0]) / maxf(1.0, float(c[1]))
	for h in [[2.2, 0.12, frac * TAU], [1.5, 0.18, frac * TAU * 0.25]]:
		var hand := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(h[1], h[0], 0.08)
		hand.mesh = hm
		hand.position = Vector3(sin(h[2]) * h[0] * 0.5, cos(h[2]) * h[0] * 0.5, 0.3)
		hand.rotation.z = -h[2]
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color(0.85, 0.65, 0.25)
		hmat.metallic = 0.6
		hand.material_override = hmat
		clock.add_child(hand)


func _exit_tree() -> void:
	if Net.stage == self:
		Net.stage = null


func _physics_process(delta: float) -> void:
	if coop:
		var flags := RemotePlayer.FLAG_DEAD if player.is_dead() else 0
		Net.send_state(delta, player.global_position, player.facing, flags)


func _process(delta: float) -> void:
	if not finished and not hud.dialog_open():
		elapsed += delta
	if not directives.has("taller"):
		hud.update_stats(TimeManager.era_name(), gears, deaths, elapsed, -1 if coop else lives)
	hud.set_recording(player.recording, player.recording_progress())

	if Input.is_action_just_pressed("menu"):
		if coop and Net.lost:
			Net.abandon()
		elif coop:
			Net.leave()
		Game.goto_menu()
		return
	if Input.is_action_just_pressed("restart"):
		_restart()
		return
	if finished and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("time")):
		if coop:
			Net.request_continue()   # siguiente stage coop (o repetir)
		elif Game.stage_key != "":
			Game.continue_campaign()
		else:
			_restart()
		return
	if coop:
		_update_partner_marker(delta)

	if _cam_locked:
		return
	# Cámara: sigue con anticipación hacia donde mira el jugador
	if not player.is_dead():
		var target := player.global_position + Vector3(player.facing * 2.5, 1.8, 0)
		_cam_focus = _cam_focus.lerp(target, 1.0 - exp(-4.0 * delta))
	if level.max_x - level.min_x < 21.0:
		_cam_focus.x = (level.min_x + level.max_x) * 0.5 - 0.5   # stage estrecho (escalada): centrado
	else:
		_cam_focus.x = clampf(_cam_focus.x, level.min_x + 10.0, level.max_x - 10.0)
	_cam_focus.y = clampf(_cam_focus.y, 6.0, level.max_y)
	camera.global_position = _cam_focus + Vector3(0, 1.2, 20.0)
	camera.look_at(_cam_focus)


func _restart() -> void:
	if coop:
		Net.request_restart()   # el anfitrión reinicia a las dos
	else:
		get_tree().reload_current_scene()


# --- Ambiente -----------------------------------------------------------

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.3
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.fog_enabled = true
	env.fog_density = 0.008
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.1
	add_child(sun)


func _build_backdrop() -> void:
	# Siluetas de fondo para dar profundidad 3D
	backdrop_mat = StandardMaterial3D.new()
	backdrop_mat.roughness = 1.0
	backdrop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var x := -10.0
	while x < level.max_x + 20.0:
		var w := rng.randf_range(6.0, 14.0)
		var h := rng.randf_range(6.0, 18.0)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, 3.0)
		mi.mesh = bm
		mi.position = Vector3(x, h * 0.5 - 4.0, rng.randf_range(-40.0, -28.0))
		mi.material_override = backdrop_mat
		add_child(mi)
		x += w * rng.randf_range(0.7, 1.2)
	# Bosque en silueta (modelos de Kenney con el color de fondo de la época)
	x = -6.0
	while x < level.max_x + 10.0:
		var tree := MeshInstance3D.new()
		tree.mesh = Art.mesh("tree-pine" if rng.randf() < 0.6 else "tree")
		var sc := rng.randf_range(3.0, 5.5)
		tree.scale = Vector3.ONE * sc
		tree.position = Vector3(x, rng.randf_range(-1.5, 0.5), rng.randf_range(-20.0, -12.0))
		tree.material_override = backdrop_mat
		add_child(tree)
		x += rng.randf_range(2.5, 6.0)


func _on_era_changed(era: int, animate := true) -> void:
	var dur := 0.25 if animate else 0.0
	var t := create_tween().set_parallel(true)
	t.tween_property(env, "background_color", SKY[era], dur)
	t.tween_property(env, "ambient_light_color", SKY[era].lerp(Color.WHITE, 0.55), dur)
	t.tween_property(env, "fog_light_color", SKY[era], dur)
	t.tween_property(sun, "light_color", SUN[era], dur)
	t.tween_property(backdrop_mat, "albedo_color", BACKDROP[era], dur)
	if animate:
		hud.flash(SUN[era])


# --- Eventos de juego -----------------------------------------------------

func _on_gear(index: int) -> void:
	gears += 1
	if coop:
		Net.send_gear(index)


func _on_eco() -> void:
	Game.record_eco()
	_death_burst(level.eco_pos)
	_flash_status("¡Eco perdido rescatado!", Color(0.75, 0.95, 1.0), 3.0)
	Input.vibrate_handheld(60)


func _on_checkpoint(pos: Vector3) -> void:
	checkpoint_pos = pos
	checkpoint_era = TimeManager.era
	if chase and chase.chain:
		chase.back_off(pos)   # la cadena de montaje: cada tramo empieza con el mismo margen


func _on_echo_recorded(frames: Array) -> void:
	_set_own_echo(frames)
	if coop:
		Net.send_echo(frames)


func _set_own_echo(frames: Array) -> void:
	if is_instance_valid(echo):
		echo.queue_free()
	echo = Echo.new()
	if coop:
		echo.setup(frames, RemotePlayer.ERA_COLOR[TimeManager.era].lerp(Color.WHITE, 0.25), TimeManager.era)
	else:
		echo.setup(frames, Echo.COLOR, TimeManager.era)
	add_child(echo)


## La carcoma alcanzó a Lía: muere como con cualquier peligro.
func chase_caught() -> void:
	player.die()


func _on_player_died() -> void:
	deaths += 1
	_death_burst(player.global_position + Vector3(0, 0.75, 0))
	# En coop no hay vidas: siempre se vuelve al checkpoint (reiniciar desincronizaría a las dos).
	if not coop and lives <= 0:
		_flash_status("Sin vidas: el stage empieza de nuevo", Color(1.0, 0.55, 0.45), 2.0)
		await get_tree().create_timer(1.3).timeout
		get_tree().reload_current_scene()
		return
	if not coop:
		lives -= 1
	await get_tree().create_timer(0.25).timeout
	hud.fade_in(0.3)
	TimeManager.set_era(checkpoint_era)
	player.respawn(checkpoint_pos)
	level.reset_traps()
	if not coop and directives.has("palancas_reinician"):
		level.reset_levers()
	_cam_focus = checkpoint_pos + Vector3(player.facing * 2.5, 1.8, 0)
	if chase:
		chase.reset_to(checkpoint_pos)


func _death_burst(pos: Vector3) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.96, 0.93, 0.86)
	for i in 10:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * 0.18
		mi.mesh = bm
		mi.material_override = m
		mi.position = pos
		add_child(mi)
		var dir := Vector3(cos(i * TAU / 10.0), sin(i * TAU / 10.0), 0)
		var t := mi.create_tween().set_parallel(true)
		t.tween_property(mi, "position", pos + dir * 1.4, 0.3).set_ease(Tween.EASE_OUT)
		t.tween_property(mi, "scale", Vector3.ONE * 0.001, 0.3)
		t.chain().tween_callback(mi.queue_free)


func _on_goal() -> void:
	if finished:
		return
	if coop:
		# Termina cuando están las dos (lo decide el anfitrión)
		Net.send_goal(true)
		hud.set_status("Esperando a tu compañera en la meta…", Color(1.0, 0.85, 0.5))
		return
	finished = true
	player.input_enabled = false
	Sfx.play("goal", 0.0, 0.0)
	Game.record_stage(gears, level.gears_total, elapsed)
	hud.show_results(elapsed, deaths, gears, "Salta para continuar" if Game.stage_key != "" else "Salta para repetir")


## Entrada a cueva: la cámara sube y gira hasta quedar cenital, y carga el stage top-down.
func _on_cave() -> void:
	if finished or coop or not directives.has("siguiente"):
		return
	finished = true
	player.input_enabled = false
	_cam_locked = true
	var p := player.global_position
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(camera, "global_position", p + Vector3(0, 14.0, 4.0), 1.4)
	t.tween_property(camera, "rotation_degrees", Vector3(-72, 0, 0), 1.4)
	t.tween_property(env, "ambient_light_energy", 0.0, 1.4)
	t.tween_property(sun, "light_energy", 0.0, 1.4)
	hud.fade_out(1.4)
	await t.finished
	Game.goto_level(directives["siguiente"])


# --- Cooperativo -------------------------------------------------------------

func _setup_coop() -> void:
	Net.stage = self
	partner = RemotePlayer.new()
	partner.era = Net.partner_era()
	add_child(partner)
	level.partner = partner
	level.plate_mask_changed.connect(Net.send_plates)
	level.crate_authority = Net.my_era() == TimeManager.Era.PAST   # el Presente no cambia el pasado
	level.crate_moved.connect(Net.send_crate)
	level.lever_changed.connect(Net.send_lever)
	level.seed_planted.connect(_on_seed_planted)
	level.goal_left.connect(_on_goal_left)
	player.pinged.connect(_on_ping)
	Net.partner_lost.connect(_on_partner_lost)
	Net.partner_back.connect(_on_partner_back)
	Net.connection_lost.connect(_on_connection_lost)
	Net.room_closed.connect(_on_room_closed)
	Net.rejoin_failed.connect(_on_rejoin_failed)
	if not directives.has("titulo"):
		hud.set_title("Cooperativo")
	hud.set_role("Eres la Lía del %s · ⌛ = señal" % TimeManager.era_name(), RemotePlayer.ERA_COLOR[TimeManager.era])
	if not Net.resume.is_empty():
		_apply_resume(Net.resume, true)   # volvió a la sala: continúa donde estaba
		Net.resume = {}
	if Net.is_host() and not Net.partner_ready:
		_on_partner_lost(false)   # reinició sin compañera: la sigue esperando


func _on_goal_left() -> void:
	if coop and not finished:
		Net.send_goal(false)
		hud.set_status("", Color.WHITE)


func _on_ping() -> void:
	_ring_fx(player.global_position, RemotePlayer.ERA_COLOR[TimeManager.era])
	Net.send_ping(player.global_position)


func _ring_fx(pos: Vector3, c: Color) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	ring.mesh = tm
	ring.rotation.x = deg_to_rad(90)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = m
	add_child(ring)
	ring.global_position = pos + Vector3(0, Player.HEIGHT * 0.5, 0.5)
	ring.scale = Vector3.ONE * 0.3
	var t := ring.create_tween().set_parallel(true)
	t.tween_property(ring, "scale", Vector3.ONE * 2.8, 0.7).set_ease(Tween.EASE_OUT)
	t.tween_property(m, "albedo_color:a", 0.0, 0.7)
	t.chain().tween_callback(ring.queue_free)


## Las Lías no se ven entre sí: la flecha del borde solo aparece unos segundos cuando
## llega una señal desde fuera de cámara, apuntando a donde se envió.
func _update_partner_marker(delta: float) -> void:
	_ping_t -= delta
	if _ping_t <= 0.0:
		hud.set_partner_marker(false, Vector2.ZERO, Color.WHITE)
		return
	var p := _ping_pos + Vector3(0, Player.HEIGHT * 0.5, 0)
	# Profundidad respecto a la cámara (unproject falla en el plano de la cámara)
	if -camera.global_transform.basis.z.dot(p - camera.global_position) < 0.5:
		hud.set_partner_marker(false, Vector2.ZERO, Color.WHITE)
		return
	var vp := get_viewport().get_visible_rect().size
	var sp := camera.unproject_position(p)
	var on_screen := sp.x > 0 and sp.x < vp.x and sp.y > 0 and sp.y < vp.y
	var center := vp * 0.5
	var dir := sp - center
	# Pegado al borde, en la franja libre de HUD y botones táctiles
	var margin := 64.0
	var edge := Vector2(clampf(sp.x, margin, vp.x - margin), clampf(sp.y, 150.0, vp.y * 0.62))
	hud.set_partner_marker(not on_screen, edge, RemotePlayer.ERA_COLOR[partner.era], dir)


func on_partner_state(pos: Vector3, f: float, flags: int, _extra := 0.0) -> void:
	if partner:
		partner.apply_state(pos, f, flags)


func on_partner_plates(mask: int) -> void:
	level.set_remote_plates(mask)


func on_partner_gear(index: int) -> void:
	if level.remove_gear(index):
		gears += 1


## La Lía local plantó una semilla (solo pasa en el Pasado).
func _on_seed_planted(index: int) -> void:
	_ring_fx(level.seed_position(index) + Vector3(0, 0.4, 0), Color(0.45, 0.9, 0.4))
	if coop:
		Net.send_seed(index)
		_flash_status("Semilla plantada: en el Presente ya es un árbol", Color(0.6, 1.0, 0.6))


func on_partner_seed(index: int) -> void:
	if level.plant(index, true):
		_ring_fx(level.seed_position(index) + Vector3(0, 1.0, 0), Color(0.45, 0.9, 0.4))
		_flash_status("%s plantó una semilla: ¡ha crecido un árbol!" % Net.partner_name(), Color(0.6, 1.0, 0.6))


func on_partner_lever(ch: int, on: bool) -> void:
	level.set_lever(ch, on, true)


func on_partner_crate(index: int, pos: Vector3) -> void:
	level.set_crate(index, pos, false)


func _flash_status(text: String, c: Color, seconds := 3.5) -> void:
	hud.set_status(text, c)
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if is_instance_valid(hud) and not hud.dialog_open() and hud._status.text == text:
			hud.set_status("", Color.WHITE))


func on_partner_ping(pos: Vector3) -> void:
	_ring_fx(pos, RemotePlayer.ERA_COLOR[Net.partner_era()])
	_ping_pos = pos
	_ping_t = PING_MARKER_TIME
	Input.vibrate_handheld(40)


func on_coop_finished() -> void:
	if finished:
		return
	finished = true
	player.input_enabled = false
	hud.set_status("", Color.WHITE)
	Sfx.play("goal", 0.0, 0.0)
	hud.show_results(elapsed, deaths, gears, "Salta para continuar" if next_coop_level() != "" else "Salta para repetir")


func next_coop_level() -> String:
	return directives.get("coop_siguiente", "")


## Eco de la compañera: se reproduce aquí (pisa botones y sirve de plataforma).
func on_partner_echo(frames: Array) -> void:
	if frames.size() < 2:
		return
	if is_instance_valid(partner_echo):
		partner_echo.queue_free()
	partner_echo = Echo.new()
	partner_echo.setup(frames, RemotePlayer.ERA_COLOR[Net.partner_era()].lerp(Color.WHITE, 0.25), Net.partner_era())
	add_child(partner_echo)


# --- Desconexiones (la sala sigue abierta en el anfitrión) ------------------------

## Estado que el anfitrión manda a la invitada cuando vuelve.
func resume_data() -> Dictionary:
	return {
		"pos": partner.feet() if partner.has_state else (_partner_last if _partner_last != Vector3.INF else level.spawn),
		"gears": level.collected_gears(),
		"count": gears,
		"elapsed": elapsed,
		"plates": level._local_mask,
		"seeds": level.planted_seeds(),
		"crates": level.crate_positions(),
		"levers": level.lever_states(),
		"echo_host": Net.pack_frames(echo.frames) if is_instance_valid(echo) else {},
		"echo_guest": Net.pack_frames(partner_echo.frames) if is_instance_valid(partner_echo) else {},
	}


## Invitada: aplica el estado del anfitrión. `move` = recolocarse (stage recién cargado).
func _apply_resume(data: Dictionary, move: bool) -> void:
	for i in data.get("gears", []):
		level.remove_gear(int(i))
	gears = int(data.get("count", gears))
	elapsed = maxf(elapsed, float(data.get("elapsed", 0.0)))
	level.set_remote_plates(int(data.get("plates", 0)))
	for i in data.get("seeds", []):
		level.plant(int(i), false)
	var levers: Array = data.get("levers", [])
	for i in levers.size():
		level.set_lever(i, levers[i], false)
	var crates: Array = data.get("crates", [])
	for i in crates.size():
		level.set_crate(i, crates[i], true)
	if move:
		var pos: Vector3 = data.get("pos", level.spawn)
		player.respawn(pos)
		_cam_focus = pos + Vector3(0, 1.8, 0)
		# Recupera los ecos: el suyo (lo guardaba el anfitrión) y el del anfitrión
		var mine := Net.unpack_frames(data.get("echo_guest", {}))
		if mine.size() > 1:
			_set_own_echo(mine)
	on_partner_echo(Net.unpack_frames(data.get("echo_host", {})))


func _wait_partner_ui() -> void:
	if partner.has_state:
		_partner_last = partner.feet()
	partner.has_state = false
	partner.visible = false
	level.set_remote_plates(0)
	player.input_enabled = false


func _resume_ui() -> void:
	hud.hide_dialog()
	if not finished:
		player.input_enabled = true
	Net.send_plates(level._local_mask)


## Anfitrión: la invitada se fue. La sala sigue abierta y la espera.
func _on_partner_lost(on_purpose: bool) -> void:
	_wait_partner_ui()
	var what := "salió de la partida" if on_purpose else "se desconectó"
	hud.show_dialog("%s %s.
Esperando a que vuelva a conectarse…

Código de sala: %s" % [Net.partner_name(), what, Net.code],
		[["Salir al menú", _leave_to_menu]])


func _on_partner_back() -> void:
	_resume_ui()
	hud.set_status("%s volvió" % Net.partner_name(), Color(0.6, 1.0, 0.7))
	get_tree().create_timer(2.0).timeout.connect(func() -> void:
		if is_instance_valid(hud):
			hud.set_status("", Color.WHITE))


## Invitada: se cortó la conexión. Puede volver mientras la sala siga abierta.
func _on_connection_lost() -> void:
	_wait_partner_ui()
	hud.show_dialog("Se perdió la conexión con la sala.",
		[["Volver a la partida", _rejoin], ["Salir al menú", _abandon_to_menu]])


func _rejoin() -> void:
	hud.show_dialog("Volviendo a la sala %s…" % Net.code, [["Salir al menú", _abandon_to_menu]])
	Net.rejoin()


func on_rejoined(data: Dictionary) -> void:
	_apply_resume(data, false)
	_resume_ui()
	if is_instance_valid(echo):
		Net.send_echo(echo.frames)   # pudo grabar uno mientras estaba sin conexión


func _on_rejoin_failed(msg: String) -> void:
	hud.show_dialog(msg, [["Reintentar", _rejoin], ["Salir al menú", _abandon_to_menu]])


func _on_room_closed() -> void:
	_wait_partner_ui()
	coop = false
	hud.show_dialog("La Lía del %s cerró la sala." % TimeManager.era_name(partner.era).capitalize(), [["Menú", Game.goto_menu]])


func _leave_to_menu() -> void:
	Net.leave()
	Game.goto_menu()


## Sin conexión no hay a quién despedirse; se conserva la sala para volver desde el lobby.
func _abandon_to_menu() -> void:
	Net.abandon()
	Game.goto_menu()

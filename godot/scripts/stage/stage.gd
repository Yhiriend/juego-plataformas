extends Node3D
## Stage lateral: arma nivel, jugador, cámara, ambiente por época, ecos, rebobinado,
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
const DEATH_REWIND_SPEED := 4   # frames de historial por frame al morir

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

var checkpoint_pos: Vector3
var checkpoint_era: int = TimeManager.Era.PRESENT
var deaths := 0
var gears := 0
var elapsed := 0.0
var finished := false
var _cam_focus := Vector3.ZERO
var _cam_locked := false
var _death_rewind_left := 0   # >0 mientras rebobina tras morir


func _ready() -> void:
	if Game.level_path != "":
		level_path = Game.level_path
	directives = Game.read_directives(level_path)
	TimeManager.set_era(TimeManager.Era.PRESENT)
	_build_environment()

	level = LevelBuilder.new()
	add_child(level)
	level.build(level_path)
	level.gear_collected.connect(_on_gear)
	level.checkpoint_reached.connect(_on_checkpoint)
	level.goal_reached.connect(_on_goal)
	level.cave_entered.connect(_on_cave)

	_build_backdrop()

	player = Player.new()
	player.echoes_enabled = directives.has("ecos")
	add_child(player)
	player.global_position = level.spawn
	player.died.connect(_on_player_died)
	player.echo_recorded.connect(_on_echo_recorded)
	level.player = player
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
	hud.fade_in()


func _physics_process(_delta: float) -> void:
	# Rebobinado tras morir: vuelve al último suelo seguro
	if _death_rewind_left > 0:
		var steps := mini(DEATH_REWIND_SPEED, _death_rewind_left)
		player.rewind_steps(steps)
		_death_rewind_left -= steps
		if _death_rewind_left <= 0:
			_end_rewind()
		return
	# Rebobinado manual (mantener deslizado / tecla Q)
	if finished or player.is_dead():
		return
	if Input.is_action_pressed("rewind") and player.has_history():
		if not player.rewinding:
			player.set_rewinding(true)
			hud.set_rewinding(true)
		player.rewind_steps(Player.REWIND_SPEED)
	elif player.rewinding:
		_end_rewind()


func _end_rewind() -> void:
	player.set_rewinding(false)
	hud.set_rewinding(false)
	if player.is_dead():
		player.revive()
	# Si al terminar quedó dentro de algo (puerta cerrada, etc.), al checkpoint
	if player.overlaps_solid_of_current_era():
		TimeManager.set_era(checkpoint_era)
		player.respawn(checkpoint_pos)


func _process(delta: float) -> void:
	if not finished:
		elapsed += delta
	hud.update_stats(TimeManager.era_name(), gears, deaths, elapsed)
	hud.set_recording(player.recording, player.recording_progress())

	if Input.is_action_just_pressed("menu"):
		Game.goto_menu()
		return
	if Input.is_action_just_pressed("restart"):
		_restart()
		return
	if finished and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("time")):
		_restart()
		return

	if _cam_locked:
		return
	# Cámara: sigue con anticipación hacia donde mira el jugador
	if not player.is_dead() or _death_rewind_left > 0:
		var target := player.global_position + Vector3(player.facing * 2.5, 1.8, 0)
		_cam_focus = _cam_focus.lerp(target, 1.0 - exp(-4.0 * delta))
	_cam_focus.x = clampf(_cam_focus.x, level.min_x + 10.0, level.max_x - 10.0)
	_cam_focus.y = clampf(_cam_focus.y, 6.0, level.max_y)
	camera.global_position = _cam_focus + Vector3(0, 1.2, 20.0)
	camera.look_at(_cam_focus)


func _restart() -> void:
	get_tree().reload_current_scene()


# --- Ambiente -----------------------------------------------------------

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.02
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


func _on_era_changed(era: int, animate := true) -> void:
	var dur := 0.25 if animate else 0.0
	var t := create_tween().set_parallel(true)
	t.tween_property(env, "background_color", SKY[era], dur)
	t.tween_property(env, "ambient_light_color", SKY[era], dur)
	t.tween_property(env, "fog_light_color", SKY[era], dur)
	t.tween_property(sun, "light_color", SUN[era], dur)
	t.tween_property(backdrop_mat, "albedo_color", BACKDROP[era], dur)
	if animate and not player.rewinding and _death_rewind_left <= 0:
		hud.flash(SUN[era])


# --- Eventos de juego -----------------------------------------------------

func _on_gear() -> void:
	gears += 1


func _on_checkpoint(pos: Vector3) -> void:
	checkpoint_pos = pos
	checkpoint_era = TimeManager.era


func _on_echo_recorded(frames: Array) -> void:
	if is_instance_valid(echo):
		echo.queue_free()
	echo = Echo.new()
	echo.setup(frames)
	add_child(echo)


func _on_player_died() -> void:
	deaths += 1
	_death_burst(player.global_position + Vector3(0, 0.75, 0))
	await get_tree().create_timer(0.25).timeout
	var frames := player.frames_to_safe_point()
	if frames > 0:
		# Rebobina hasta el último suelo seguro
		player.set_rewinding(true)
		hud.set_rewinding(true)
		_death_rewind_left = frames
	else:
		TimeManager.set_era(checkpoint_era)
		player.respawn(checkpoint_pos)
		_cam_focus = checkpoint_pos + Vector3(player.facing * 2.5, 1.8, 0)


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
		t.tween_property(mi, "scale", Vector3.ZERO, 0.3)
		t.chain().tween_callback(mi.queue_free)


func _on_goal() -> void:
	if finished:
		return
	finished = true
	player.input_enabled = false
	hud.show_results(elapsed, deaths, gears)


## Entrada a cueva: la cámara sube y gira hasta quedar cenital, y carga el stage top-down.
func _on_cave() -> void:
	if finished or not directives.has("siguiente"):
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

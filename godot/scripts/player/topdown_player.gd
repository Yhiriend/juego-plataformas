class_name TopDownPlayer
extends CharacterBody3D
## Lía en vista cenital (stages de sombra) con la Luz del Tiempo en forma de HALO.
##
##  - Sin pulsar: una brasa pequeña. Solo ilumina (no altera el tiempo). Gratis.
##  - Mantener el botón: el halo crece. Dentro del halo es el PASADO y las sombras no entran.
##    Gasta energía (más cuanto más grande).
##  - Toque corto: destello que aturde a las sombras cercanas.
##  - Agua (Mundo 2, casillas `~`): sin luz se va más despacio y se gasta el aire; el halo
##    (el Pasado) seca el agua alrededor y deja respirar. El stage pone `submerged`.
##  - Ecos (Mundo 3, `@ecos`): no hay halo; mantener el botón graba un eco (hasta 5 s) y al
##    soltarlo el eco repite el camino en bucle (ver TopDownEcho).

signal died
signal flashed(radius: float)
signal pinged   # guía (coop): tocar el botón manda una señal
signal echo_recorded(frames: Array)

## Cooperativo: la Lía del Pasado es la GUÍA. No lleva farol (en su época la cueva estaba
## iluminada): el botón solo manda señales.
var guide := false
## Stage con ecos: el botón graba en vez de encender el halo.
var echoes := false

const SPEED := 3.0
const ACCEL := 22.0
const RADIUS := 0.35
const HEIGHT := 1.5

const HALO_MIN := 1.0          # radio al empezar a mantener
const HALO_MAX := 4.5
const HALO_GROW := 6.0         # unidades/s al crecer
const HALO_SHRINK := 10.0      # unidades/s al encogerse
const EMBER_RANGE := 2.2       # luz visual de la brasa
const DRAIN_MIN := 4.0         # energía/s con el halo pequeño
const DRAIN_MAX := 12.0        # energía/s con el halo al máximo
const ENERGY_MAX := 100.0
const TAP_TIME := 0.2          # pulsación más corta que esto = destello
const FLASH_COST := 20.0
const FLASH_RADIUS := 5.5
const FLASH_COOLDOWN := 1.2

const HALO_COLOR := Color(1.0, 0.75, 0.4)
const BREATH := 4.0            # segundos de aire bajo el agua
const BREATH_REFILL := 4.0     # aire/s al respirar (lleno en 1 s)
const WATER_SPEED := 0.7       # factor de velocidad en el agua

var input_enabled := true
var energy := ENERGY_MAX
var halo := 0.0                # radio actual del halo del tiempo (0 = apagado)
var holding := false
var submerged := false         # lo pone el stage: en agua y sin luz
var breath := BREATH
var recording := false
var _time_held := 0.0
var _rec: Array = []      # {pos, rot}
var _rec_done := false    # grabación terminada (por tiempo): no empezar otra hasta soltar

var _press_time := 0.0
var _flash_cd := 0.0
var _dead := false
var _visual: Node3D
var _model: Node3D
var _anim: AnimationPlayer
var _ember: OmniLight3D
var _halo_light: OmniLight3D
var _ring: MeshInstance3D
var _disc: MeshInstance3D
var _disc_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _lamp_mesh: MeshInstance3D
var _breath_label: Label3D


func _ready() -> void:
	collision_layer = TimeManager.bit(TimeManager.LAYER_PLAYER)
	collision_mask = TimeManager.bit(TimeManager.LAYER_SHARED)
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = RADIUS
	shape.height = HEIGHT
	cs.shape = shape
	cs.position.y = HEIGHT * 0.5
	add_child(cs)

	_visual = Node3D.new()
	add_child(_visual)
	# Lía (personaje de Kenney); el modelo mira a +Z y el farol va delante (-Z): se gira 180°
	_model = Art.character(Player.MODEL)
	_model.scale = Vector3.ONE * HEIGHT / 0.907
	_model.rotation.y = PI
	_visual.add_child(_model)
	_anim = Art.anim_player(_model)
	# Farol de mano (la brasa)
	var lamp := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.14
	lm.height = 0.28
	lamp.mesh = lm
	lamp.position = Vector3(0.0, 1.0, -0.38)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = HALO_COLOR
	lmat.emission_enabled = true
	lmat.emission = HALO_COLOR * 1.5
	lamp.material_override = lmat
	_visual.add_child(lamp)
	_lamp_mesh = lamp

	_ember = OmniLight3D.new()
	_ember.position.y = 1.4
	_ember.omni_range = EMBER_RANGE
	_ember.light_energy = 0.9
	_ember.light_color = Color(1.0, 0.85, 0.65)
	add_child(_ember)

	_halo_light = OmniLight3D.new()
	_halo_light.position.y = 2.2
	_halo_light.light_color = HALO_COLOR
	_halo_light.light_energy = 2.4
	_halo_light.shadow_enabled = true
	_halo_light.visible = false
	add_child(_halo_light)

	# Disco y anillo en el suelo marcan el borde del halo
	_disc_mat = StandardMaterial3D.new()
	_disc_mat.albedo_color = Color(HALO_COLOR, 0.10)
	_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_disc = MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 1.0
	dm.bottom_radius = 1.0
	dm.height = 0.02
	dm.radial_segments = 48
	_disc.mesh = dm
	_disc.material_override = _disc_mat
	_disc.position.y = 0.02
	add_child(_disc)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(HALO_COLOR, 0.7)
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.96
	tm.outer_radius = 1.0
	tm.rings = 48
	_ring.mesh = tm
	_ring.material_override = _ring_mat
	_ring.position.y = 0.04
	add_child(_ring)
	_update_halo_visual()
	if guide:
		_ember.visible = false
		_lamp_mesh.visible = false


func _physics_process(delta: float) -> void:
	if _dead:
		return
	var dir := Vector2.ZERO
	if input_enabled:
		dir = snap8(Input.get_vector("move_left", "move_right", "move_up", "move_down"))
	var target := Vector3(dir.x, 0, dir.y) * SPEED * (WATER_SPEED if submerged else 1.0)
	velocity = velocity.move_toward(target, ACCEL * delta)
	velocity.y = 0.0
	move_and_slide()
	position.y = 0.0
	if dir.length() > 0.2:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-dir.x, -dir.y), 1.0 - exp(-12.0 * delta))
	if _anim:
		var want := "walk" if velocity.length() > 0.5 else "idle"
		if _anim.current_animation != want:
			_anim.play(want, 0.12)

	if echoes:
		_handle_echo(delta)
	else:
		_handle_light(delta)
	_update_breath(delta)


## Solo 8 direcciones (N, NE, E, SE, S, SO, O, NO): con el joystick analógico era fácil
## desviarse un poco y caer por un lado de un puente o de un camino de baldosas.
## Conserva la inclinación (empujar poco = andar más despacio).
const DIRS8 := [Vector2(1, 0), Vector2(0.70710678, 0.70710678), Vector2(0, 1), Vector2(-0.70710678, 0.70710678),
	Vector2(-1, 0), Vector2(-0.70710678, -0.70710678), Vector2(0, -1), Vector2(0.70710678, -0.70710678)]


static func snap8(v: Vector2) -> Vector2:
	if v.length() < 0.05:
		return Vector2.ZERO
	return DIRS8[posmod(roundi(v.angle() / (PI / 4.0)), 8)] * minf(v.length(), 1.0)


func _update_breath(delta: float) -> void:
	if submerged:
		breath -= delta
	else:
		breath = minf(BREATH, breath + BREATH_REFILL * delta)
	var show := breath < BREATH - 0.01
	if _breath_label == null:
		if not show:
			return
		_breath_label = Label3D.new()
		_breath_label.font_size = 110
		_breath_label.pixel_size = 0.006
		_breath_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_breath_label.no_depth_test = true
		_breath_label.outline_size = 10
		_breath_label.position = Vector3(0, HEIGHT + 0.5, 0)
		add_child(_breath_label)
	_breath_label.visible = show
	_breath_label.text = "○".repeat(ceili(maxf(breath, 0.0)))
	_breath_label.modulate = Color(1.0, 0.5, 0.45) if breath < 1.5 else Color(0.75, 0.95, 1.0)
	if breath <= 0.0:
		die()


func _handle_echo(delta: float) -> void:
	if recording:
		_rec.append({"pos": global_position, "rot": _visual.rotation.y})
		if _rec.size() >= Player.ECHO_MAX_FRAMES:
			_stop_recording()
	if input_enabled and Input.is_action_pressed("time"):
		_time_held += delta
		if _time_held >= Player.HOLD_TO_RECORD and not recording and not _rec_done:
			_start_recording()
	else:
		_time_held = 0.0
		_rec_done = false
		if recording:
			_stop_recording()


func _start_recording() -> void:
	recording = true
	_rec.clear()
	_ring_mat.albedo_color = Color(Echo.COLOR, 0.8)
	_ring.scale = Vector3(0.7, 1, 0.7)
	_ring.visible = true
	Sfx.play("rec_start", -2.0, 0.0)


func _stop_recording() -> void:
	if not recording:
		return
	recording = false
	_rec_done = true
	_ring.visible = false
	Sfx.play("rec_stop", -2.0, 0.0)
	if _rec.size() > 10:
		echo_recorded.emit(_rec.duplicate())
	_rec.clear()


func recording_progress() -> float:
	return float(_rec.size()) / Player.ECHO_MAX_FRAMES


func _handle_light(delta: float) -> void:
	if guide:
		if input_enabled and Input.is_action_just_pressed("time"):
			pinged.emit()
		return
	_flash_cd -= delta
	var pressed := input_enabled and Input.is_action_pressed("time")
	if input_enabled and Input.is_action_just_pressed("time"):
		_press_time = 0.0
	if pressed:
		_press_time += delta

	holding = pressed and energy > 0.0
	if holding:
		halo = maxf(halo, HALO_MIN)
		halo = minf(halo + HALO_GROW * delta, HALO_MAX)
		var t := (halo - HALO_MIN) / (HALO_MAX - HALO_MIN)
		energy = maxf(0.0, energy - lerpf(DRAIN_MIN, DRAIN_MAX, t) * delta)
	else:
		halo = maxf(0.0, halo - HALO_SHRINK * delta)

	if input_enabled and Input.is_action_just_released("time") and _press_time < TAP_TIME:
		_flash()
	_update_halo_visual()


func _flash() -> void:
	if _flash_cd > 0.0 or energy < FLASH_COST:
		Input.vibrate_handheld(60)
		return
	energy -= FLASH_COST
	_flash_cd = FLASH_COOLDOWN
	Input.vibrate_handheld(40)
	flashed.emit(FLASH_RADIUS)
	# Onda visual
	var wave := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	wave.mesh = tm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.95, 0.8, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wave.material_override = m
	get_parent().add_child(wave)
	wave.global_position = global_position + Vector3(0, 0.3, 0)
	wave.scale = Vector3.ONE * 0.5
	var t := wave.create_tween().set_parallel(true)
	t.tween_property(wave, "scale", Vector3.ONE * FLASH_RADIUS, 0.35).set_ease(Tween.EASE_OUT)
	t.tween_property(m, "albedo_color:a", 0.0, 0.35)
	t.chain().tween_callback(wave.queue_free)
	var f := create_tween()
	f.tween_property(_ember, "light_energy", 6.0, 0.05)
	f.tween_property(_ember, "light_energy", 0.9, 0.3)


func _update_halo_visual() -> void:
	var on := halo > 0.05
	_disc.visible = on
	_ring.visible = on
	_halo_light.visible = on
	if on:
		_disc.scale = Vector3(halo, 1, halo)
		_ring.scale = Vector3(halo, 1, halo)
		_halo_light.omni_range = halo * 1.5
		# Parpadeo con poca energía
		_ring_mat.albedo_color.a = 0.7 if energy > 20.0 else (0.7 if randf() > 0.2 else 0.15)


## ¿El punto (XZ) está dentro del halo del tiempo? (sin contar oclusión)
func in_halo(p: Vector3) -> bool:
	if _dead or halo <= 0.05:
		return false
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() <= halo


func recharge() -> void:
	if energy < ENERGY_MAX - 1.0:
		energy = ENERGY_MAX


func die() -> void:
	if _dead:
		return
	_dead = true
	velocity = Vector3.ZERO
	_stop_recording()
	Sfx.play("death", 0.0, 0.0)
	halo = 0.0
	_update_halo_visual()
	Input.vibrate_handheld(90)
	var t := create_tween()
	t.tween_property(_visual, "scale", Vector3(0.01, 0.01, 0.01), 0.3)
	died.emit()


func respawn(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	_visual.scale = Vector3.ONE
	_dead = false
	energy = ENERGY_MAX
	halo = 0.0
	breath = BREATH
	submerged = false


func is_dead() -> bool:
	return _dead

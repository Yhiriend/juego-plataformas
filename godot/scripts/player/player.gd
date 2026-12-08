class_name Player
extends CharacterBody3D
## Lía (vista lateral): movimiento de plataformas (eje Z bloqueado), cambio de época,
## grabación de Ecos y rebobinado. El origen del nodo está a la altura de los pies.

signal died
signal switch_blocked
signal era_switched
signal echo_recorded(frames: Array)
signal recording_changed(active: bool)
signal pinged   # cooperativo: tocar ⌛ manda una señal a la compañera

# --- Ajuste fino del movimiento (1 unidad = 1 bloque) ---
const RUN_SPEED := 7.0
const ACCEL_GROUND := 70.0
const DECEL_GROUND := 90.0
const ACCEL_AIR := 45.0
const JUMP_HEIGHT := 3.2
const GRAVITY_UP := 38.0       # subiendo con el botón mantenido
const GRAVITY_DOWN := 64.0     # cayendo o tras soltar el botón
const JUMP_CUT := 0.5          # al soltar salto mientras sube
const MAX_FALL := 24.0
const COYOTE_TIME := 0.10
const JUMP_BUFFER := 0.12

# --- Agua (Mundo 2): cada época tiene su nivel ---
const SWIM_SPEED := 4.5
const SWIM_ACCEL := 22.0
const SWIM_RISE := 4.0       # manteniendo salto
const SWIM_SINK := 2.0       # sin tocar nada
const SWIM_DIVE := 5.0       # manteniendo abajo
const SWIM_DAMP := 30.0      # frenada vertical al entrar en el agua
const BREATH := 5.0          # segundos con la cabeza bajo el agua
const SWIM_LEAP := 2.8       # salto al salir del agua: los pies llegan a ~2 sobre la superficie
const CURRENT_SPEED := 8.0   # corriente horizontal (más que nadar: no se nada en contra)
const CURRENT_ACCEL := 40.0
const CURRENT_RISE := 8.0    # surtidor
const CURRENT_LIFT := 140.0

const RADIUS := 0.35
const HEIGHT := 1.5

# --- Tiempo ---
const HOLD_TO_RECORD := 0.28   # segundos manteniendo ⌛ para empezar a grabar
const ECHO_MAX_FRAMES := 300   # 5 s a 60 Hz
const HISTORY_FRAMES := 300    # 5 s de historial para rebobinar
const REWIND_SPEED := 2        # frames de historial consumidos por frame

const BODY_COLOR := Color(1, 1, 1, 0)          # tinte apagado
const RECORD_COLOR := Color(0.55, 0.8, 1.0, 0.5)
const MODEL := "character-oopi"
const MODEL_SCALE := 1.65

var input_enabled := true
var echoes_enabled := false
var coop := false   # cooperativo: la época queda fija y ⌛ manda una señal
var facing := 1.0
var kill_y := -4.0
var recording := false
var rewinding := false
## Altura de la superficie del agua en cada época (índice = TimeManager.Era); -INF = sin agua.
var water_levels := [-INF, -INF]
var water: Water   # la pone el stage si hay @agua
var tide: Tide     # corrientes (Mundo 2); la pone el stage
var breath := BREATH
var _breath_label: Label3D

var _coyote := 0.0
var _buffer := 0.0
var _dead := false
var _was_on_floor := false
var _squash := Vector2.ONE
var _visual: Node3D
var _body_mat: StandardMaterial3D
var _model: Node3D
var _anim: AnimationPlayer

var _time_pressing := false
var _time_held := 0.0
var _echo_frames: Array = []
var _history: Array = []   # Array[Dictionary] {pos, vel, era, facing, safe}


func _ready() -> void:
	collision_layer = TimeManager.bit(TimeManager.LAYER_PLAYER)
	floor_snap_length = 0.15
	var cs := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS
	shape.height = HEIGHT
	cs.shape = shape
	cs.position.y = HEIGHT * 0.5
	add_child(cs)
	_build_visual()
	_update_mask()
	TimeManager.era_changed.connect(_on_era_changed)


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.position.y = HEIGHT * 0.5
	add_child(_visual)
	# Lía: personaje low-poly de Kenney (CC0), de 1,5 de alto, mirando de tres cuartos.
	_model = Art.character(MODEL)
	_model.scale = Vector3.ONE * MODEL_SCALE
	_model.position.y = -HEIGHT * 0.5
	_model.rotation.y = deg_to_rad(60)
	_visual.add_child(_model)
	_anim = Art.anim_player(_model)
	# Tinte por encima del modelo (grabando, golpe, rebobinado). Transparente = sin tinte.
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = BODY_COLOR
	_body_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_body_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Art.set_overlay(_model, _body_mat)


func _play(anim: String) -> void:
	if _anim and _anim.current_animation != anim and _anim.has_animation(anim):
		_anim.play(anim, 0.12)


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if rewinding:
		return  # el stage controla el rebobinado

	var dir := Input.get_axis("move_left", "move_right") if input_enabled else 0.0
	var on_floor := is_on_floor()

	# Horizontal
	var accel := ACCEL_GROUND if on_floor else ACCEL_AIR
	if absf(dir) < 0.01 and on_floor:
		accel = DECEL_GROUND
	if not in_water():
		velocity.x = move_toward(velocity.x, dir * RUN_SPEED, accel * delta)
	if absf(dir) > 0.1:
		facing = signf(dir)

	if in_water():
		_swim(dir, delta)
	else:
		_land_physics(on_floor, delta)
	if tide != null:
		_apply_current(dir, delta)

	_handle_time_button(delta)

	var vy := velocity.y
	var was_wet := in_water()
	var vx := velocity.x
	var belt := _belt_speed()
	velocity.x += belt
	move_and_slide()
	if belt != 0.0:
		# La cinta mueve a Lía pero no se suma a su propia velocidad (contra un muro, solo se anula
		# lo que empuja hacia él: alejarse caminando siempre funciona)
		velocity.x = 0.0 if is_on_wall() and signf(vx) == -signf(get_wall_normal().x) else vx
	if in_water() != was_wet and absf(vy) > 3.0:
		Sfx.play("splash", -6.0)
	position.z = 0.0
	velocity.z = 0.0
	_update_breath(delta)

	if is_on_floor() and not _was_on_floor:
		_squash = Vector2(1.2, 0.8)
		if vy < -6.0:
			Sfx.play("land")
	_was_on_floor = is_on_floor()

	if recording:
		_echo_frames.append({"pos": global_position, "facing": facing})
		if _echo_frames.size() >= ECHO_MAX_FRAMES:
			_stop_recording()

	_push_history()

	if global_position.y < kill_y or _touching_hazard() or breath <= 0.0:
		die()


func _land_physics(on_floor: bool, delta: float) -> void:
	# Coyote time y buffer de salto
	_coyote = COYOTE_TIME if on_floor else _coyote - delta
	if input_enabled and Input.is_action_just_pressed("jump"):
		_buffer = JUMP_BUFFER
	else:
		_buffer -= delta

	if _buffer > 0.0 and _coyote > 0.0:
		velocity.y = sqrt(2.0 * GRAVITY_UP * JUMP_HEIGHT)
		_buffer = 0.0
		_coyote = 0.0
		_squash = Vector2(0.8, 1.2)
		Sfx.play("jump")

	var holding_jump := input_enabled and Input.is_action_pressed("jump")
	if Input.is_action_just_released("jump") and velocity.y > 0.0:
		velocity.y *= JUMP_CUT
	var g := GRAVITY_UP if (velocity.y > 0.0 and holding_jump) else GRAVITY_DOWN
	velocity.y = maxf(velocity.y - g * delta, -MAX_FALL)


# --- Agua ---------------------------------------------------------------------

func water_surface() -> float:
	if water != null:   # con esclusas, el agua depende de la columna
		return water.surface_at(global_position.x, TimeManager.era)
	return water_levels[TimeManager.era]


## Nadando: con el centro del cuerpo bajo la superficie.
func in_water() -> bool:
	return global_position.y + HEIGHT * 0.5 < water_surface()


func head_under() -> bool:
	return global_position.y + HEIGHT - 0.1 < water_surface()


## Mantener salto = nadar hacia arriba (y, al llegar a la superficie, saltar fuera);
## abajo = bucear; sin tocar nada se hunde despacio.
func _swim(dir: float, delta: float) -> void:
	velocity.x = move_toward(velocity.x, dir * SWIM_SPEED, SWIM_ACCEL * delta)
	_coyote = 0.0
	_buffer = 0.0
	var up := input_enabled and Input.is_action_pressed("jump")
	var down := input_enabled and Input.is_action_pressed("move_down")
	var center := global_position.y + HEIGHT * 0.5
	if up and center > water_surface() - 0.5:
		velocity.y = sqrt(2.0 * GRAVITY_UP * SWIM_LEAP)   # sale del agua de un salto
		_squash = Vector2(0.8, 1.2)
		return
	var target := SWIM_RISE if up else (-SWIM_DIVE if down else -SWIM_SINK)
	velocity.y = move_toward(velocity.y, target, SWIM_DAMP * delta)


## Corrientes: las horizontales arrastran en el agua; los surtidores suben dentro y fuera de ella.
func _apply_current(dir: float, delta: float) -> void:
	var c := tide.current_at(global_position + Vector3(0, HEIGHT * 0.5, 0), TimeManager.era)
	if c == Vector2.ZERO:
		return
	if c.x != 0.0 and in_water():
		velocity.x = move_toward(velocity.x, dir * SWIM_SPEED + c.x * CURRENT_SPEED, CURRENT_ACCEL * delta)
	if c.y > 0.0:
		velocity.y = move_toward(velocity.y, CURRENT_RISE, CURRENT_LIFT * delta)


func _update_breath(delta: float) -> void:
	if head_under():
		breath -= delta
	else:
		breath = BREATH
	if _breath_label == null:
		if not head_under():
			return
		_breath_label = Label3D.new()
		_breath_label.font_size = 110
		_breath_label.pixel_size = 0.006
		_breath_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_breath_label.no_depth_test = true
		_breath_label.outline_size = 10
		_breath_label.modulate = Color(0.75, 0.95, 1.0)
		_breath_label.position = Vector3(0, HEIGHT + 0.6, 0.5)
		add_child(_breath_label)
	_breath_label.visible = head_under()
	var n := ceili(maxf(breath, 0.0))
	_breath_label.text = "○".repeat(n)
	_breath_label.modulate = Color(1.0, 0.5, 0.45) if breath < 2.0 else Color(0.75, 0.95, 1.0)


func _process(delta: float) -> void:
	_squash = _squash.lerp(Vector2.ONE, 1.0 - exp(-14.0 * delta))
	_visual.scale = Vector3(facing * _squash.x, _squash.y, 1.0)
	if is_on_floor():
		_play("sprint" if absf(velocity.x) > 5.0 else ("walk" if absf(velocity.x) > 0.4 else "idle"))
	else:
		_play("jump" if velocity.y > 0.0 else "fall")


# --- Botón de tiempo: tocar = época, mantener = eco ------------------------

func _handle_time_button(delta: float) -> void:
	if not input_enabled:
		return
	if Input.is_action_just_pressed("time"):
		if not echoes_enabled:
			_tap_time()
			return
		_time_pressing = true
		_time_held = 0.0
	if not _time_pressing:
		return
	if Input.is_action_pressed("time"):
		_time_held += delta
		if _time_held >= HOLD_TO_RECORD and not recording and _echo_frames.is_empty():
			_start_recording()
	else:
		_time_pressing = false
		if recording:
			_stop_recording()
		elif _time_held < HOLD_TO_RECORD:
			_tap_time()
		_echo_frames.clear()


## Toque corto de ⌛: en solo cambia de época; en coop (época fija) manda una señal.
func _tap_time() -> void:
	if coop:
		pinged.emit()
	else:
		try_switch_era()


func _start_recording() -> void:
	recording = true
	_echo_frames.clear()
	_body_mat.albedo_color = RECORD_COLOR
	Input.vibrate_handheld(30)
	Sfx.play("rec_start", -2.0, 0.0)
	recording_changed.emit(true)


func _stop_recording() -> void:
	if not recording:
		return
	recording = false
	_body_mat.albedo_color = BODY_COLOR
	recording_changed.emit(false)
	Sfx.play("rec_stop", -2.0, 0.0)
	if _echo_frames.size() > 10:
		echo_recorded.emit(_echo_frames.duplicate())
	# Se mantiene lleno hasta soltar el botón (evita regrabar sin querer)
	if not Input.is_action_pressed("time"):
		_echo_frames.clear()


func recording_progress() -> float:
	return float(_echo_frames.size()) / ECHO_MAX_FRAMES


# --- Épocas ---------------------------------------------------------------

func try_switch_era() -> bool:
	var target := TimeManager.other_era()
	var target_solid := TimeManager.bit(TimeManager.solid_layer(target))
	if _overlaps(target_solid, false, 0.06):
		_blocked_feedback()
		switch_blocked.emit()
		return false
	TimeManager.set_era(target)
	Sfx.play("to_past" if target == TimeManager.Era.PAST else "to_present", -2.0, 0.0)
	Input.vibrate_handheld(20)
	era_switched.emit()
	return true


func _on_era_changed(_era: int) -> void:
	_update_mask()


func _update_mask() -> void:
	collision_mask = TimeManager.bit(TimeManager.LAYER_SHARED) \
		| TimeManager.bit(TimeManager.solid_layer(TimeManager.era)) \
		| TimeManager.bit(TimeManager.LAYER_ECHO)


func _touching_hazard() -> bool:
	var mask := TimeManager.bit(TimeManager.LAYER_HAZARD_SHARED) \
		| TimeManager.bit(TimeManager.hazard_layer(TimeManager.era))
	return _overlaps(mask, true, 0.12)


## ¿La cápsula del jugador (encogida `shrink`) toca algo en `mask`?
func _overlaps(mask: int, areas: bool, shrink: float) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = RADIUS - shrink
	shape.height = HEIGHT - shrink * 2.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), global_position + Vector3(0, HEIGHT * 0.5, 0))
	q.collision_mask = mask
	q.collide_with_areas = areas
	q.collide_with_bodies = not areas
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func overlaps_solid_of_current_era() -> bool:
	return _overlaps(collision_mask & ~TimeManager.bit(TimeManager.LAYER_ECHO), false, 0.06)


func _blocked_feedback() -> void:
	Input.vibrate_handheld(70)
	Sfx.play("hit", -6.0)
	var t := create_tween()
	t.tween_property(_body_mat, "albedo_color", Color(1, 0.25, 0.25, 0.7), 0.05)
	t.tween_property(_body_mat, "albedo_color", BODY_COLOR, 0.25)
	var s := create_tween()
	s.tween_property(_visual, "position:x", 0.12, 0.04)
	s.tween_property(_visual, "position:x", -0.12, 0.06)
	s.tween_property(_visual, "position:x", 0.0, 0.04)


# --- Historial y rebobinado -------------------------------------------------

func _push_history() -> void:
	_history.append({
		"pos": global_position,
		"vel": velocity,
		"era": TimeManager.era,
		"facing": facing,
		"safe": _is_safe_ground(),
	})
	if _history.size() > HISTORY_FRAMES:
		_history.pop_front()


## Velocidad de la cinta transportadora que Lía pisa (0 si no está sobre una).
func _belt_speed() -> float:
	if not is_on_floor():
		return 0.0
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_collider() as Node
		if c.get_normal().y > 0.7 and n != null and n.has_meta("belt"):
			return float(n.get_meta("belt"))
	return 0.0


## Suelo firme que no sea un eco ni esté junto a un peligro.
func _is_safe_ground() -> bool:
	if not is_on_floor():
		return false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y > 0.7 and c.get_collider() is Node and (c.get_collider() as Node).is_in_group("echo"):
			return false
	return true


func has_history() -> bool:
	return not _history.is_empty()


## Retrocede `steps` frames del historial. Devuelve false si ya no queda.
func rewind_steps(steps: int) -> bool:
	var snap: Dictionary = {}
	for i in steps:
		if _history.is_empty():
			break
		snap = _history.pop_back()
	if snap.is_empty():
		return false
	global_position = snap["pos"]
	velocity = snap["vel"]
	facing = snap["facing"]
	TimeManager.set_era(snap["era"])
	return not _history.is_empty()


## Frames a retroceder hasta el último suelo seguro con al menos `min_age` frames.
## -1 si no hay ninguno.
func frames_to_safe_point(min_age: int = 30) -> int:
	for i in range(_history.size() - 1 - min_age, -1, -1):
		if _history[i]["safe"]:
			return _history.size() - i
	return -1


func set_rewinding(active: bool) -> void:
	rewinding = active
	_body_mat.albedo_color = Color(0.85, 0.75, 0.55, 0.5) if active else BODY_COLOR
	if active:
		_visual.visible = true
		if recording:
			_stop_recording()


# --- Muerte / reaparición ---------------------------------------------------

func die() -> void:
	if _dead:
		return
	_dead = true
	velocity = Vector3.ZERO
	_visual.visible = false
	Sfx.play("death", 0.0, 0.0)
	if recording:
		_stop_recording()
	Input.vibrate_handheld(90)
	died.emit()


func revive() -> void:
	_dead = false
	_visual.visible = true
	_coyote = 0.0
	_buffer = 0.0


func respawn(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	_history.clear()
	breath = BREATH
	revive()
	_squash = Vector2(0.7, 1.3)


func is_dead() -> bool:
	return _dead

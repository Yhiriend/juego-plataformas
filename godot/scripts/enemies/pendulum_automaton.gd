class_name PendulumAutomaton
extends Node3D
## Guardián del piso 1 de la Torre (directiva `@jefe pendulo`): el Autómata del Péndulo.
## En el Presente su péndulo barre el escenario: la bola y el brazo matan. En el Pasado el
## autómata está en construcción y no ataca (se ve el péndulo en fantasma, para saber dónde está).
## Para vencerlo hay que poner sus 3 frenos: una caja sobre cada botón del Presente (`4`, `5`, `6`);
## tu peso no basta. Cada freno puesto acelera el péndulo.
## `@pendulo x y largo amplitud` (grados): pivote, largo del brazo y amplitud del vaivén.

const PERIODS := [6.0, 5.0, 4.5]   # segundos por vaivén completo, por frenos puestos
const BOB_RADIUS := 1.3
const ARM_WIDTH := 0.3
const METAL := Color(0.55, 0.5, 0.48)
const BRASS := Color(0.85, 0.65, 0.3)
const EYE := Color(1.0, 0.35, 0.25)
const HEALED := Color(0.45, 0.95, 0.5)
const GHOST := Color(0.45, 0.25, 0.25, 0.45)   # fantasma en el Pasado: se ve sobre el ámbar

var stage: Node3D
var pivot := Vector3(27, 60, 0)
var length := 56.0
var amplitude := deg_to_rad(25.0)
var phase := 0.0          # el ángulo es amplitude * sin(phase)
var brakes := 0
var active := true
var _locked := [false, false, false]
var _channels: Array[int] = []   # canales con freno en el mapa
var _swing: Node3D
var _areas: Array[Area3D] = []
var _solid_mats: Array[StandardMaterial3D] = []
var _eye_mat: StandardMaterial3D
var _brake_marks: Array = []     # canal -> Node3D (abrazadera al ponerse)


func setup(st: Node3D) -> void:
	stage = st
	var args: PackedStringArray = str(st.directives.get("pendulo", "")).split(" ", false)
	if args.size() >= 4:
		pivot = Vector3(float(args[0]), float(args[1]), 0)
		length = float(args[2])
		amplitude = deg_to_rad(float(args[3]))
	for ch in 3:
		if not st.level.plate_positions(ch).is_empty():
			_channels.append(ch)
	_build()
	st.hud.counter_text = "Frenos 0/%d" % _channels.size()
	TimeManager.era_changed.connect(_on_era)
	_on_era(TimeManager.era)
	st._flash_status("Pon los %d frenos: una caja sobre cada botón del Presente" % _channels.size(),
		BRASS.lightened(0.3), 5.0)


func brakes_total() -> int:
	return _channels.size()


## Ángulo actual (radianes; positivo = bola a la derecha).
func angle() -> float:
	return amplitude * sin(phase)


func period() -> float:
	return PERIODS[mini(brakes, PERIODS.size() - 1)]


## Segundos hasta que el péndulo vuelva a pasar por la vertical.
func time_to_center() -> float:
	var ph := fposmod(phase, PI)
	return (PI - ph) / (TAU / period())


func bob_position() -> Vector3:
	var a := angle()
	return pivot + Vector3(length * sin(a), -length * cos(a), 0)


# --- Construcción ---------------------------------------------------------------

func _build() -> void:
	# Cuerpo del autómata: asoma por lo alto del escenario (el péndulo cuelga de la torre, más arriba)
	var head := Vector3(pivot.x, stage.level.max_y + 3.0, 0)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(9, 6, 2)
	body.mesh = bm
	body.position = head + Vector3(0, 0, -3.5)
	body.material_override = _flat(METAL.darkened(0.35))
	add_child(body)
	_eye_mat = _flat(EYE)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = EYE
	for sx in [-2.0, 2.0]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.8
		em.height = 1.0
		eye.mesh = em
		eye.position = head + Vector3(sx, 0.8, -2.4)
		eye.material_override = _eye_mat
		add_child(eye)
	# El péndulo: gira en torno al pivote
	_swing = Node3D.new()
	_swing.position = pivot
	add_child(_swing)
	var hub := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 1.2
	hm.bottom_radius = 1.2
	hm.height = 0.6
	hub.mesh = hm
	hub.rotation.x = PI * 0.5
	hub.position.z = -0.6
	_swing.add_child(_solid(hub, BRASS))
	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(ARM_WIDTH, length, ARM_WIDTH)
	arm.mesh = am
	arm.position.y = -length * 0.5
	_swing.add_child(_solid(arm, METAL))
	var bob := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = BOB_RADIUS
	sm.height = BOB_RADIUS * 2.0
	bob.mesh = sm
	bob.position.y = -length
	_swing.add_child(_solid(bob, METAL.darkened(0.15)))
	for i in 8:
		var a := TAU * i / 8.0
		var spike := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.28
		cm.height = 0.7
		spike.mesh = cm
		spike.position = Vector3(cos(a), sin(a), 0) * (BOB_RADIUS + 0.2) + Vector3(0, -length, 0)
		spike.rotation.z = a - PI * 0.5
		_swing.add_child(_solid(spike, Color(0.85, 0.85, 0.9)))
	# Peligro del Presente: bola y brazo
	_areas.append(_hazard(Vector3(0, -length, 0), SphereShape3D.new()))
	(_areas[0].get_child(0).shape as SphereShape3D).radius = BOB_RADIUS - 0.1
	var arm_shape := BoxShape3D.new()
	arm_shape.size = Vector3(ARM_WIDTH, length - BOB_RADIUS, 1.0)
	_areas.append(_hazard(Vector3(0, -(length - BOB_RADIUS) * 0.5, 0), arm_shape))
	_apply_angle()


func _solid(mi: MeshInstance3D, c: Color) -> MeshInstance3D:
	var m := _flat(c)
	mi.material_override = m
	_solid_mats.append(m)
	return mi


func _hazard(offset: Vector3, shape: Shape3D) -> Area3D:
	var area := Area3D.new()
	area.collision_layer = TimeManager.bit(TimeManager.LAYER_HAZARD_PRESENT)
	area.collision_mask = 0
	area.monitoring = false
	area.position = offset
	var cs := CollisionShape3D.new()
	cs.shape = shape
	area.add_child(cs)
	_swing.add_child(area)
	return area


## En el Pasado el autómata está a medio construir: el péndulo se ve en fantasma.
func _on_era(era: int) -> void:
	var past := era == TimeManager.Era.PAST
	for m in _solid_mats:
		if not m.has_meta("base"):
			m.set_meta("base", m.albedo_color)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if past else BaseMaterial3D.TRANSPARENCY_DISABLED
		m.albedo_color = GHOST if past else m.get_meta("base")


# --- Vaivén y frenos ------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if stage == null or stage.finished:
		return
	if active:
		phase += TAU / period() * delta
		_apply_angle()
		_check_brakes()


func _apply_angle() -> void:
	_swing.rotation.z = angle()


func _check_brakes() -> void:
	for ch in _channels:
		if _locked[ch]:
			continue
		var i: int = stage.level.crate_on_plate(ch)
		if i >= 0:
			_set_brake(ch, i)


func _set_brake(ch: int, crate: int) -> void:
	_locked[ch] = true
	stage.level.lock_crate(crate)
	brakes += 1
	stage.hud.counter_text = "Frenos %d/%d" % [brakes, _channels.size()]
	var pos: Vector3 = stage.level.crate_positions()[crate]
	_clamp_visual(pos)
	stage._ring_fx(pos, BRASS)
	Input.vibrate_handheld(120)
	Sfx.play("hit", 0.0, 0.0)
	if brakes >= _channels.size():
		_win()
	else:
		stage._flash_status("¡Freno %d/%d!  El péndulo se acelera…" % [brakes, _channels.size()], BRASS.lightened(0.3))


## Abrazadera de latón sobre la caja que hace de freno.
func _clamp_visual(pos: Vector3) -> void:
	var clamp := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.75
	clamp.mesh = tm
	clamp.rotation.x = PI * 0.5
	clamp.position = pos + Vector3(0, 0, 0.6)
	var m := _flat(BRASS)
	m.emission_enabled = true
	m.emission = BRASS * 0.5
	clamp.material_override = m
	add_child(clamp)
	clamp.scale = Vector3.ONE * 0.05
	clamp.create_tween().tween_property(clamp, "scale", Vector3.ONE, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_brake_marks.append(clamp)


## Con los tres frenos el péndulo se para y el autómata se apaga.
func _win() -> void:
	active = false
	for a in _areas:
		a.collision_layer = 0
	_eye_mat.albedo_color = HEALED
	_eye_mat.emission = HEALED
	var t := create_tween()
	t.tween_property(_swing, "rotation:z", 0.0, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	stage._flash_status("¡El Autómata del Péndulo se detiene!", HEALED, 6.0)
	await get_tree().create_timer(2.2).timeout
	if is_instance_valid(stage) and not stage.finished:
		stage._on_goal()


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	m.metallic = 0.3
	return m

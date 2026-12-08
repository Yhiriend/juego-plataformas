class_name ClockMaster
extends Node3D
## Jefe del Mundo 3 (directiva `@jefe relojero`, con `@ecos`): el Maestro Relojero.
## Sus puntos débiles son 3 muelles de cuerda (`K` en el mapa): se rompen al tocarlos, pero
## ninguno se alcanza sin ayuda del eco. `F` marca su cara.
## Ataques:
##  - Copia los ecos de Lía: una copia de cuerda recorre el mismo camino que el eco, COPY_DELAY
##    segundos después, y mata al tocarla (no es sólida; quien está de pie en la cabeza del eco
##    no la toca: es más baja que el eco).
##  - Deja caer engranajes donde está Lía (una sombra avisa); caen hasta lo primero sólido.

const COPY_DELAY := 1.5
const DROP_EVERY := [3.4, 2.8, 2.2]   # segundos entre engranajes, por muelles rotos
const DROP_WARN := 1.0
const DROP_SPEED := 22.0
const GEAR_RADIUS := 0.55
const HIT_PAD := 0.45
const SPRING := Color(1.0, 0.75, 0.3)
const BRASS := Color(0.78, 0.6, 0.3)
const WOOD := Color(0.42, 0.28, 0.2)
const COPY_COLOR := Color(0.55, 0.2, 0.45)
const EYE := Color(1.0, 0.45, 0.2)
const HEALED := Color(0.45, 0.95, 0.8)

var stage: Node3D
var broken := 0
var active := true
var attacks := true              # los tests pueden apagar los engranajes
var copy: Node3D                 # la copia de cuerda (visible cuando sigue a un eco)
var copy_on := false             # la copia mata ahora mismo
var _springs: Array = []         # {node, coil, pos, alive}
var _face: Node3D
var _eye_mat: StandardMaterial3D
var _copy_mat: StandardMaterial3D
var _copy_area: Area3D
var _copy_anim: AnimationPlayer
var _copy_visual: Node3D
var _copy_last := Vector3.ZERO
var _history: Array = []         # [pos, alpha, facing] del eco, un elemento por fotograma
var _drop_t := 2.5
var _drops: Array[Node3D] = []
var _t := 0.0


func setup(st: Node3D) -> void:
	stage = st
	for p in st.level.markers.get("K", []):
		_make_spring(p)
	for p in st.level.markers.get("F", []):
		_make_face(p)
	_make_copy()
	st.player.echo_recorded.connect(func(_f: Array) -> void: _history.clear())
	_update_hud()
	st._flash_status("Rompe sus muelles… y cuidado: el Maestro copia tus ecos", SPRING.lightened(0.3), 5.0)


func springs_total() -> int:
	return _springs.size()


func spring_positions() -> Array:
	var out := []
	for s in _springs:
		out.append(s["pos"])
	return out


# --- Construcción ---------------------------------------------------------------

func _make_spring(pos: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	# Soporte hacia el fondo (el brazo del Maestro)
	var rod := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.1
	rm.bottom_radius = 0.16
	rm.height = 2.0
	rod.mesh = rm
	rod.rotation.x = PI * 0.5
	rod.position.z = -1.0
	rod.material_override = _flat(BRASS.darkened(0.3))
	holder.add_child(rod)
	# Muelle en espiral: anillos que giran
	var coil := Node3D.new()
	holder.add_child(coil)
	var m := _flat(SPRING)
	m.emission_enabled = true
	m.emission = SPRING * 0.8
	m.metallic = 0.6
	for i in 4:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.12 + i * 0.1
		tm.outer_radius = 0.18 + i * 0.1
		ring.mesh = tm
		ring.rotation.x = PI * 0.5
		ring.material_override = m
		coil.add_child(ring)
	var core := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.14
	cm.height = 0.28
	core.mesh = cm
	core.material_override = m
	coil.add_child(core)
	_springs.append({"node": holder, "coil": coil, "pos": pos, "alive": true})


func _make_face(pos: Vector3) -> void:
	_face = Node3D.new()
	_face.position = pos + Vector3(0, 0, 1.05)
	add_child(_face)
	# Esfera de reloj como cara
	var dial := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 1.6
	dm.bottom_radius = 1.6
	dm.height = 0.15
	dial.mesh = dm
	dial.rotation.x = PI * 0.5
	dial.material_override = _flat(Color(0.95, 0.9, 0.78))
	_face.add_child(dial)
	var rim := MeshInstance3D.new()
	var rmesh := TorusMesh.new()
	rmesh.inner_radius = 1.55
	rmesh.outer_radius = 1.8
	rim.mesh = rmesh
	rim.rotation.x = PI * 0.5
	rim.material_override = _flat(BRASS)
	_face.add_child(rim)
	_eye_mat = _flat(EYE)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = EYE
	for sx in [-0.6, 0.6]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.25
		em.height = 0.3
		eye.mesh = em
		eye.position = Vector3(sx, 0.4, 0.12)
		eye.material_override = _eye_mat
		_face.add_child(eye)
	# Bigote de agujas
	for sx in [-1.0, 1.0]:
		var hand := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(1.0, 0.12, 0.06)
		hand.mesh = hm
		hand.position = Vector3(sx * 0.55, -0.45, 0.12)
		hand.rotation.z = sx * 0.3
		hand.material_override = _flat(Color(0.15, 0.12, 0.1))
		_face.add_child(hand)
	# Sombrero de copa del relojero
	var hat := MeshInstance3D.new()
	var hatm := CylinderMesh.new()
	hatm.top_radius = 0.9
	hatm.bottom_radius = 0.9
	hatm.height = 1.3
	hat.mesh = hatm
	hat.position = Vector3(0, 2.4, -0.3)
	hat.material_override = _flat(Color(0.12, 0.1, 0.12))
	_face.add_child(hat)
	var brim := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.4
	bm.bottom_radius = 1.4
	bm.height = 0.15
	brim.mesh = bm
	brim.position = Vector3(0, 1.8, -0.3)
	brim.material_override = hat.material_override
	_face.add_child(brim)
	# Engranajes que giran detrás, en el cuerpo del Maestro
	for i in 3:
		var gear := MeshInstance3D.new()
		var gm := CylinderMesh.new()
		gm.top_radius = 1.2 - i * 0.25
		gm.bottom_radius = gm.top_radius
		gm.height = 0.2
		gear.mesh = gm
		gear.rotation.x = PI * 0.5
		gear.position = Vector3(-1.2 + i * 1.4, -3.0 + i * 0.9, -0.4)
		gear.material_override = _flat(BRASS.darkened(0.15 * i))
		gear.set_meta("spin", 1.0 if i % 2 == 0 else -1.4)
		_face.add_child(gear)


## La copia de cuerda: con la forma de Lía, oscura y con una llave de cuerda en la espalda.
func _make_copy() -> void:
	copy = Node3D.new()
	copy.name = "CopiaDeCuerda"
	copy.visible = false
	add_child(copy)
	_copy_visual = Node3D.new()
	_copy_visual.position.y = Player.HEIGHT * 0.5
	copy.add_child(_copy_visual)
	_copy_mat = StandardMaterial3D.new()
	_copy_mat.albedo_color = Color(COPY_COLOR, 0.85)
	_copy_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_copy_mat.emission_enabled = true
	_copy_mat.emission = COPY_COLOR * 0.5
	_copy_mat.metallic = 0.5
	var model := Art.character("character-oozi")
	model.scale = Vector3.ONE * Player.MODEL_SCALE
	model.position.y = -Player.HEIGHT * 0.5
	model.rotation.y = deg_to_rad(60)
	_copy_visual.add_child(model)
	Art.set_override(model, _copy_mat)
	_copy_anim = Art.anim_player(model)
	var key := MeshInstance3D.new()
	var km := BoxMesh.new()
	km.size = Vector3(0.5, 0.12, 0.08)
	key.mesh = km
	key.position = Vector3(0, 0.15, -0.45)
	key.material_override = _flat(BRASS)
	key.name = "Llave"
	_copy_visual.add_child(key)
	_copy_area = Area3D.new()
	_copy_area.collision_layer = 0
	_copy_area.collision_mask = 0
	_copy_area.monitoring = false
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.5, 1.2, 1.0)   # más baja que el eco: su cabeza sigue siendo segura
	cs.shape = sh
	cs.position.y = 0.6
	_copy_area.add_child(cs)
	copy.add_child(_copy_area)


# --- Bucle ------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	for s in _springs:
		if s["alive"]:
			(s["coil"] as Node3D).rotation.z = _t * 3.0
	if _face:
		for c in _face.get_children():
			if c.has_meta("spin"):
				(c as Node3D).rotate_y(delta * float(c.get_meta("spin")))


func _physics_process(delta: float) -> void:
	_follow_echo(delta)
	if not active or stage.finished:
		return
	var p: Player = stage.player
	if p.is_dead() or p.rewinding:
		return
	for s in _springs:
		if s["alive"] and _touching(p, s["pos"]):
			_break(s)
			if not active:
				return
	if not attacks:
		return
	_drop_t -= delta
	if _drop_t <= 0.0:
		_drop_t = DROP_EVERY[mini(broken, DROP_EVERY.size() - 1)]
		_drop_gear(p.global_position.x)


## La copia ocupa el sitio que tenía el eco hace COPY_DELAY segundos.
func _follow_echo(delta: float) -> void:
	var echo = stage.echo
	if not active or not is_instance_valid(echo) or echo.frames.is_empty():
		_history.clear()
		_set_copy(false, 0.0)
		return
	_history.append([echo.global_position, echo._mat.albedo_color.a, echo._visual.scale.x])
	var lag := int(round(COPY_DELAY * Engine.physics_ticks_per_second))
	if _history.size() <= lag:
		_set_copy(false, 0.0)
		return
	var h: Array = _history.pop_front()
	var pos: Vector3 = h[0]
	copy.global_position = pos
	_copy_visual.scale.x = h[2]
	_animate_copy(pos, delta)
	_set_copy(true, h[1])


func _set_copy(on: bool, alpha: float) -> void:
	copy.visible = on and alpha > 0.02
	_copy_mat.albedo_color.a = clampf(alpha / 0.55, 0.0, 1.0) * 0.85
	copy_on = on and alpha > 0.3
	_copy_area.collision_layer = TimeManager.bit(TimeManager.LAYER_HAZARD_SHARED) if copy_on else 0


func _animate_copy(pos: Vector3, delta: float) -> void:
	if _copy_anim == null or delta <= 0.0:
		return
	var v := (pos - _copy_last) / delta
	_copy_last = pos
	var a := "idle"
	if absf(v.y) > 1.5:
		a = "jump" if v.y > 0.0 else "fall"
	elif absf(v.x) > 5.0:
		a = "sprint"
	elif absf(v.x) > 0.4:
		a = "walk"
	if _copy_anim.current_animation != a and _copy_anim.has_animation(a):
		_copy_anim.play(a, 0.12)


func _touching(p: Player, pos: Vector3) -> bool:
	var f := p.global_position
	return absf(pos.x - f.x) < Player.RADIUS + HIT_PAD and pos.y > f.y - HIT_PAD and pos.y < f.y + Player.HEIGHT + HIT_PAD


func _break(s: Dictionary) -> void:
	s["alive"] = false
	broken += 1
	var n: Node3D = s["node"]
	var t := n.create_tween()
	t.tween_property(n, "scale", Vector3.ONE * 1.8, 0.12)
	t.tween_property(n, "scale", Vector3.ONE * 0.001, 0.2)
	t.tween_callback(n.queue_free)
	Input.vibrate_handheld(120)
	Sfx.play("hit", 0.0, 0.0)
	stage._ring_fx(n.global_position, SPRING)
	_shake_face()
	_update_hud()
	if broken >= _springs.size():
		_win()
	else:
		stage._flash_status("¡Muelle %d/%d!  El Maestro acelera…" % [broken, _springs.size()], SPRING.lightened(0.3))


func _update_hud() -> void:
	stage.hud.counter_text = "Muelles %d/%d" % [broken, _springs.size()]


func _shake_face() -> void:
	if _face == null:
		return
	var base := _face.position
	var t := _face.create_tween()
	for i in 6:
		t.tween_property(_face, "position", base + Vector3(0.25 if i % 2 == 0 else -0.25, 0, 0), 0.05)
	t.tween_property(_face, "position", base, 0.05)


func _win() -> void:
	active = false
	_set_copy(false, 0.0)
	for d in _drops:
		if is_instance_valid(d):
			d.queue_free()
	_drops.clear()
	if _eye_mat:
		_eye_mat.albedo_color = HEALED
		_eye_mat.emission = HEALED
	stage._flash_status("¡El Maestro Relojero se queda sin cuerda!", HEALED, 6.0)
	if _face:
		var t := _face.create_tween()
		t.tween_property(_face, "rotation:z", -0.5, 1.2).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(_face, "position:y", _face.position.y - 1.0, 1.2)
	await get_tree().create_timer(2.2).timeout
	if is_instance_valid(stage) and not stage.finished:
		stage._on_goal()


# --- Engranajes que caen -----------------------------------------------------------

## Altura de lo primero sólido bajo (x, desde arriba).
func _ground_below(x: float) -> float:
	var from := Vector3(x, float(stage.level.max_y) - 0.7, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -80, 0),
		TimeManager.bit(TimeManager.LAYER_SHARED))
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return float(hit["position"].y) if not hit.is_empty() else 0.0


func _drop_gear(x: float) -> void:
	var ground := _ground_below(x)
	var top := float(stage.level.max_y) - 0.9
	var drop := Node3D.new()
	drop.position = Vector3(x, ground, 0)
	add_child(drop)
	_drops.append(drop)
	# Aviso: sombra en el suelo que crece
	var shadow := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = GEAR_RADIUS + 0.15
	sm.bottom_radius = GEAR_RADIUS + 0.15
	sm.height = 0.04
	shadow.mesh = sm
	shadow.position.y = 0.03
	var smat := _flat(Color(0.05, 0.03, 0.05, 0.6))
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow.material_override = smat
	shadow.scale = Vector3(0.2, 1, 0.2)
	drop.add_child(shadow)
	# El engranaje, de canto, arriba temblando
	var gear := Node3D.new()
	gear.position.y = top - ground
	drop.add_child(gear)
	var gmat := _flat(BRASS)
	gmat.metallic = 0.7
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = GEAR_RADIUS
	dm.bottom_radius = GEAR_RADIUS
	dm.height = 0.3
	disc.mesh = dm
	disc.rotation.x = PI * 0.5
	disc.material_override = gmat
	gear.add_child(disc)
	for i in 8:
		var tooth := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.2, 0.22, 0.3)
		tooth.mesh = tm
		var a := TAU * i / 8.0
		tooth.position = Vector3(cos(a), sin(a), 0) * (GEAR_RADIUS + 0.08)
		tooth.rotation.z = a
		tooth.material_override = gmat
		gear.add_child(tooth)
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = GEAR_RADIUS
	cs.shape = sh
	area.add_child(cs)
	gear.add_child(area)
	var fall := maxf(0.05, (top - ground - GEAR_RADIUS) / DROP_SPEED)
	var t := drop.create_tween()
	t.tween_property(shadow, "scale", Vector3.ONE, DROP_WARN)
	t.parallel().tween_property(gear, "rotation:z", TAU, DROP_WARN)
	t.tween_callback(func() -> void:
		area.collision_layer = TimeManager.bit(TimeManager.LAYER_HAZARD_SHARED))
	t.tween_property(gear, "position:y", GEAR_RADIUS, fall).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		Sfx.play_at("press", drop.global_position, 14.0))
	t.tween_interval(0.3)
	t.tween_callback(func() -> void:
		area.collision_layer = 0)
	t.tween_property(gear, "scale", Vector3.ONE * 0.01, 0.3)
	t.tween_callback(func() -> void:
		_drops.erase(drop)
		drop.queue_free())


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.7
	return m

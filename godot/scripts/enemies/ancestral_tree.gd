class_name AncestralTree
extends Node3D
## Jefe del Mundo 1 (directiva `@jefe arbol`). En el Presente el Árbol Ancestral está
## corrompido: lanza raíces desde el suelo y le caen bellotas. En el Pasado es un brote y no ataca.
## Para vencerlo: en el Pasado se plantan semillas; en el Presente sus árboles llevan hasta
## los corazones (`K` en el mapa) que cuelgan de la copa. Lía los rompe al tocarlos.
## `F` en el mapa marca la cara del tronco.

const ROOT_EVERY := [3.0, 2.3, 1.7]     # segundos entre raíces, por fase (corazones rotos)
const ACORN_EVERY := [1.9, 1.3, 0.85]   # segundos entre bellotas, por fase
const ROOT_WARN := 0.9
const ROOT_UP := 0.9
const ROOT_HEIGHT := 3.2
const ACORN_GRAVITY := 14.0
const CORE_COLOR := Color(0.75, 0.3, 0.95)
const HEALED := Color(0.45, 0.95, 0.5)

var stage: Node3D
var broken := 0
var active := true
var _cores: Array = []          # {node, mat, alive}
var _hazards: Array[Node3D] = []
var _face: Node3D
var _eye_mat: StandardMaterial3D
var _root_t := 2.2
var _acorn_t := 1.6


func setup(st: Node3D) -> void:
	stage = st
	for p in st.level.markers.get("K", []):
		_make_core(p)
	for p in st.level.markers.get("F", []):
		_make_face(p)
	TimeManager.era_changed.connect(_on_era)
	_on_era(TimeManager.era)
	st._flash_status("Planta en el Pasado y trepa en el Presente: rompe los %d corazones" % _cores.size(),
		Color(1.0, 0.85, 0.5), 5.0)


func cores_total() -> int:
	return _cores.size()


# --- Corazones y cara ----------------------------------------------------------

func _make_core(pos: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	var vine := MeshInstance3D.new()
	var vm := CylinderMesh.new()
	vm.top_radius = 0.05
	vm.bottom_radius = 0.05
	vm.height = 1.2
	vine.mesh = vm
	vine.position.y = 0.8
	vine.material_override = _flat(Color(0.3, 0.22, 0.25))
	holder.add_child(vine)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.42
	sm.height = 0.84
	orb.mesh = sm
	var m := _flat(CORE_COLOR)
	m.emission_enabled = true
	m.emission = CORE_COLOR * 0.9
	orb.material_override = m
	holder.add_child(orb)
	var light := OmniLight3D.new()
	light.light_color = CORE_COLOR
	light.omni_range = 3.0
	light.light_energy = 1.2
	holder.add_child(light)
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = TimeManager.bit(TimeManager.LAYER_PLAYER)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.55
	cs.shape = sh
	area.add_child(cs)
	holder.add_child(area)
	var core := {"node": holder, "mat": m, "alive": true}
	_cores.append(core)
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is Player and core["alive"] and TimeManager.era == TimeManager.Era.PRESENT:
			_break(core))


func _make_face(pos: Vector3) -> void:
	_face = Node3D.new()
	_face.position = pos + Vector3(0, 0, 1.05)
	add_child(_face)
	_eye_mat = _flat(CORE_COLOR)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = CORE_COLOR
	for sx in [-0.9, 0.9]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.32
		em.height = 0.4
		eye.mesh = em
		eye.position = Vector3(sx, 0.6, 0)
		eye.material_override = _eye_mat
		_face.add_child(eye)
		var brow := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.8, 0.16, 0.2)
		brow.mesh = bm
		brow.position = Vector3(sx, 1.05, 0)
		brow.rotation.z = deg_to_rad(-20.0 * signf(sx))
		brow.material_override = _flat(Color(0.18, 0.12, 0.12))
		_face.add_child(brow)
	var mouth := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(1.4, 0.35, 0.2)
	mouth.mesh = mm
	mouth.position = Vector3(0, -0.6, 0)
	mouth.material_override = _flat(Color(0.08, 0.05, 0.08))
	_face.add_child(mouth)


func _break(core: Dictionary) -> void:
	core["alive"] = false
	broken += 1
	var n: Node3D = core["node"]
	var t := n.create_tween()
	t.tween_property(n, "scale", Vector3.ONE * 1.8, 0.12)
	t.tween_property(n, "scale", Vector3.ONE * 0.001, 0.2)
	t.tween_callback(n.queue_free)
	Input.vibrate_handheld(120)
	Sfx.play("hit", 0.0, 0.0)
	stage._ring_fx(n.global_position, CORE_COLOR)
	_shake_face()
	if broken >= _cores.size():
		_win()
	else:
		stage._flash_status("¡Corazón %d/%d!  El árbol se enfada…" % [broken, _cores.size()], CORE_COLOR.lightened(0.3))


func _shake_face() -> void:
	if _face == null:
		return
	var base := _face.position
	var t := _face.create_tween()
	for i in 6:
		t.tween_property(_face, "position", base + Vector3(0.25 if i % 2 == 0 else -0.25, 0, 0), 0.05)
	t.tween_property(_face, "position", base, 0.05)


## Sin corazones corruptos el árbol sana: se acaban los ataques y termina el stage.
func _win() -> void:
	active = false
	for h in _hazards:
		if is_instance_valid(h):
			h.queue_free()
	_hazards.clear()
	if _eye_mat:
		_eye_mat.albedo_color = HEALED
		_eye_mat.emission = HEALED
	stage._flash_status("¡El Árbol Ancestral ha sanado!", HEALED, 6.0)
	await get_tree().create_timer(2.2).timeout
	if is_instance_valid(stage) and not stage.finished:
		stage._on_goal()


func _on_era(era: int) -> void:
	var present := era == TimeManager.Era.PRESENT
	for c in _cores:
		if c["alive"]:
			(c["node"] as Node3D).visible = present
	if _face:
		_face.visible = present
	for h in _hazards:
		if is_instance_valid(h):
			h.visible = present


# --- Ataques (solo existen en el Presente) ------------------------------------------

func _physics_process(delta: float) -> void:
	if not active or stage.finished:
		return
	var p: Player = stage.player
	if p.is_dead() or p.rewinding:
		return
	var phase := mini(broken, ROOT_EVERY.size() - 1)
	_root_t -= delta
	if _root_t <= 0.0:
		_root_t = ROOT_EVERY[phase]
		_spawn_root(p.global_position.x)
	_acorn_t -= delta
	if _acorn_t <= 0.0:
		_acorn_t = ACORN_EVERY[phase]
		_spawn_acorn(p.global_position.x + randf_range(-3.5, 3.5))


## Raíz: aviso en el suelo y luego brota (peligro del Presente, alcanza las copas bajas).
func _spawn_root(x: float) -> void:
	var ground := _surface_below(Vector3(x, 2.2, 0))
	if ground == INF:
		return
	var root := Node3D.new()
	root.position = Vector3(x, ground, 0)
	add_child(root)
	_hazards.append(root)
	root.visible = TimeManager.era == TimeManager.Era.PRESENT
	var warn := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 0.55
	wm.bottom_radius = 0.55
	wm.height = 0.04
	warn.mesh = wm
	warn.position.y = 0.03
	var wmat := _flat(Color(0.9, 0.3, 0.4))
	wmat.emission_enabled = true
	wmat.emission = Color(0.9, 0.2, 0.3)
	warn.material_override = wmat
	root.add_child(warn)
	var spike := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.02
	pm.bottom_radius = 0.38
	pm.height = ROOT_HEIGHT
	spike.mesh = pm
	spike.position.y = ROOT_HEIGHT * 0.5
	spike.material_override = _flat(Color(0.35, 0.2, 0.22))
	spike.scale = Vector3(1, 0.01, 1)
	root.add_child(spike)
	var t := root.create_tween()
	t.tween_property(warn, "scale", Vector3(1.3, 1, 1.3), ROOT_WARN * 0.5)
	t.tween_property(warn, "scale", Vector3(0.9, 1, 0.9), ROOT_WARN * 0.5)
	t.tween_callback(func() -> void:
		warn.visible = false
		_add_hazard(root, Vector3(0, ROOT_HEIGHT * 0.5, 0), Vector3(0.6, ROOT_HEIGHT, 1.0)))
	t.tween_property(spike, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(ROOT_UP)
	t.tween_property(spike, "scale", Vector3(1, 0.01, 1), 0.25)
	t.tween_callback(func() -> void:
		_hazards.erase(root)
		root.queue_free())


## Bellota: cae desde la copa con una sombra en el suelo que avisa dónde.
func _spawn_acorn(x: float) -> void:
	x = clampf(x, stage.level.min_x + 1.5, stage.level.max_x - 2.0)
	var start := Vector3(x, stage.level.max_y - 3.0, 0)
	var ground := _surface_below(start)
	if ground == INF:
		return
	var acorn := Node3D.new()
	acorn.position = start
	add_child(acorn)
	_hazards.append(acorn)
	acorn.visible = TimeManager.era == TimeManager.Era.PRESENT
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.62
	body.mesh = sm
	body.material_override = _flat(Color(0.55, 0.36, 0.2))
	acorn.add_child(body)
	var cap := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.3
	cm.height = 0.3
	cap.mesh = cm
	cap.position.y = 0.2
	cap.material_override = _flat(Color(0.3, 0.2, 0.12))
	acorn.add_child(cap)
	_add_hazard(acorn, Vector3.ZERO, Vector3(0.5, 0.6, 1.0))
	var shadow := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.35
	dm.bottom_radius = 0.35
	dm.height = 0.02
	shadow.mesh = dm
	var shm := _flat(Color(0, 0, 0, 0.45))
	shm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow.material_override = shm
	shadow.top_level = true
	acorn.add_child(shadow)
	shadow.global_position = Vector3(x, ground + 0.02, 0)
	acorn.set_meta("vy", 0.0)
	acorn.set_meta("ground", ground)


func _add_hazard(parent: Node3D, offset: Vector3, size: Vector3) -> void:
	var area := Area3D.new()
	area.collision_layer = TimeManager.bit(TimeManager.LAYER_HAZARD_PRESENT)
	area.collision_mask = 0
	area.monitoring = false
	area.position = offset
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	area.add_child(cs)
	parent.add_child(area)


func _process(delta: float) -> void:
	for h in _hazards.duplicate():
		if not is_instance_valid(h) or not h.has_meta("vy"):
			continue
		var vy: float = minf(float(h.get_meta("vy")) + ACORN_GRAVITY * delta, 12.0)
		h.set_meta("vy", vy)
		h.position.y -= vy * delta
		if h.position.y <= float(h.get_meta("ground")) + 0.28:
			_hazards.erase(h)
			h.queue_free()


## Altura de la superficie (compartida o del Presente) bajo `from`; INF si no hay.
func _surface_below(from: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -30, 0))
	q.collision_mask = TimeManager.bit(TimeManager.LAYER_SHARED) | TimeManager.bit(TimeManager.LAYER_PRESENT)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"].y if hit else INF


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m

class_name Leviathan
extends Node3D
## Jefe del Mundo 2 (directiva `@jefe leviatan`, con `@agua`). La serpiente marina tiene puntos
## débiles (agallas, `K` en el mapa) que están ACORAZADOS mientras quedan bajo el agua de la época
## actual. Para romper uno hay que tocarlo cuando está al aire:
##  - Entre el agua del Pasado y la del Presente: nadar hasta él en el Presente y cambiar al
##    Pasado; el agua baja, la agalla queda al aire y Lía, pegada a ella, la rompe.
##  - Por encima del agua del Presente: se alcanza saltando desde el agua o desde una balsa.
## Ataca con coletazos: un remolino avisa dónde y la cola sale del fondo (en las dos épocas).
## `F` en el mapa marca su cabeza.

const SLAM_EVERY := [2.8, 2.2, 1.8, 1.5]   # segundos entre coletazos, por agallas rotas
const SLAM_WARN := 1.1
const SLAM_UP := 0.7
const SLAM_WIDTH := 1.3
const HIT_PAD := 0.45            # margen para tocar una agalla
const GILL := Color(1.0, 0.55, 0.25)
const ARMOR := Color(0.25, 0.3, 0.38)
const SCALE_COL := Color(0.18, 0.36, 0.42)
const HEALED := Color(0.45, 0.95, 0.8)

var stage: Node3D
var broken := 0
var active := true
var attacks := true              # los tests pueden apagarlos
var _gills: Array = []           # {node, mat, shell, pos, alive}
var _slams: Array[Node3D] = []
var _face: Node3D
var _eye_mat: StandardMaterial3D
var _slam_t := 2.5
var _slam_top := 12.0


func setup(st: Node3D) -> void:
	stage = st
	if st.water != null:
		_slam_top = maxf(st.water.levels[0], st.water.levels[1]) + 3.5
	for p in st.level.markers.get("K", []):
		_make_gill(p)
	for p in st.level.markers.get("F", []):
		_make_head(p)
	_make_body()
	_update_hud()
	st._flash_status("¡Déjale las agallas al aire!", GILL.lightened(0.3), 5.0)


func gills_total() -> int:
	return _gills.size()


func gill_positions() -> Array:
	var out := []
	for g in _gills:
		out.append(g["pos"])
	return out


## ¿La agalla `i` está al aire en la época actual?
func exposed(i: int) -> bool:
	var g: Dictionary = _gills[i]
	var pos: Vector3 = g["pos"]
	return pos.y > _surface(pos.x)


func _surface(x: float) -> float:
	if stage.water == null:
		return -INF
	return stage.water.surface_at(x, TimeManager.era)


# --- Construcción ---------------------------------------------------------------

func _make_gill(pos: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	# Tallo hacia el cuerpo (detrás)
	var stalk := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.28
	cm.bottom_radius = 0.4
	cm.height = 2.2
	stalk.mesh = cm
	stalk.rotation.x = PI * 0.5
	stalk.position.z = -1.1
	stalk.material_override = _flat(SCALE_COL)
	holder.add_child(stalk)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	orb.mesh = sm
	var m := _flat(GILL)
	m.emission_enabled = true
	m.emission = GILL * 0.9
	orb.material_override = m
	holder.add_child(orb)
	# Coraza: una concha que la cubre mientras está bajo el agua
	var shell := MeshInstance3D.new()
	var shm := SphereMesh.new()
	shm.radius = 0.62
	shm.height = 1.24
	shell.mesh = shm
	var sh_mat := _flat(ARMOR)
	sh_mat.metallic = 0.6
	shell.material_override = sh_mat
	holder.add_child(shell)
	_gills.append({"node": holder, "mat": m, "shell": shell, "pos": pos, "alive": true})


func _make_head(pos: Vector3) -> void:
	_face = Node3D.new()
	_face.position = pos + Vector3(0, 0, 1.05)
	add_child(_face)
	_eye_mat = _flat(GILL)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = GILL
	for sx in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.38
		em.height = 0.5
		eye.mesh = em
		eye.position = Vector3(sx, 0.7, 0)
		eye.material_override = _eye_mat
		_face.add_child(eye)
	var jaw := MeshInstance3D.new()
	var jm := BoxMesh.new()
	jm.size = Vector3(2.6, 0.4, 0.2)
	jaw.mesh = jm
	jaw.position = Vector3(0, -0.7, 0)
	jaw.material_override = _flat(Color(0.05, 0.08, 0.1))
	_face.add_child(jaw)
	for i in 5:
		var tooth := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.0
		tm.bottom_radius = 0.12
		tm.height = 0.35
		tooth.mesh = tm
		tooth.rotation.z = PI
		tooth.position = Vector3(-1.0 + i * 0.5, -0.4, 0.05)
		tooth.material_override = _flat(Color(0.95, 0.93, 0.85))
		_face.add_child(tooth)


## Lomo de la serpiente al fondo: arcos que salen del agua entre la cabeza y la izquierda.
func _make_body() -> void:
	var lv: LevelBuilder = stage.level
	var x1: float = _face.position.x if _face else lv.max_x
	var x := x1 - 4.0
	var mat := _flat(SCALE_COL)
	while x > lv.min_x + 4.0:
		var arch := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.6
		tm.outer_radius = 2.6
		arch.mesh = tm
		arch.rotation.x = PI * 0.5
		arch.position = Vector3(x, 2.0, -2.6)
		arch.material_override = mat
		add_child(arch)
		x -= 7.0


# --- Bucle ------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not active or stage.finished:
		return
	var p: Player = stage.player
	if p.is_dead() or p.rewinding:
		return
	# Agallas: coraza según el agua, y rotas al tocarlas al aire
	for i in _gills.size():
		var g: Dictionary = _gills[i]
		if not g["alive"]:
			continue
		var open := exposed(i)
		(g["shell"] as Node3D).visible = not open
		if open and _touching(p, g["pos"]):
			_break(g)
	if not attacks:
		return
	_slam_t -= delta
	if _slam_t <= 0.0:
		_slam_t = SLAM_EVERY[mini(broken, SLAM_EVERY.size() - 1)]
		var x := clampf(p.global_position.x, stage.level.min_x + 6.5, (_face.position.x - 3.0) if _face else stage.level.max_x)
		_spawn_slam(x)


func _touching(p: Player, pos: Vector3) -> bool:
	var f := p.global_position
	return absf(pos.x - f.x) < Player.RADIUS + HIT_PAD and pos.y > f.y - HIT_PAD and pos.y < f.y + Player.HEIGHT + HIT_PAD


func _break(g: Dictionary) -> void:
	g["alive"] = false
	broken += 1
	var n: Node3D = g["node"]
	var t := n.create_tween()
	t.tween_property(n, "scale", Vector3.ONE * 1.8, 0.12)
	t.tween_property(n, "scale", Vector3.ONE * 0.001, 0.2)
	t.tween_callback(n.queue_free)
	Input.vibrate_handheld(120)
	Sfx.play("hit", 0.0, 0.0)
	stage._ring_fx(n.global_position, GILL)
	_shake_head()
	_update_hud()
	if broken >= _gills.size():
		_win()
	else:
		stage._flash_status("¡Agalla %d/%d!  El Leviatán se agita…" % [broken, _gills.size()], GILL.lightened(0.3))


func _update_hud() -> void:
	stage.hud.counter_text = "Agallas %d/%d" % [broken, _gills.size()]


func _shake_head() -> void:
	if _face == null:
		return
	var base := _face.position
	var t := _face.create_tween()
	for i in 6:
		t.tween_property(_face, "position", base + Vector3(0.3 if i % 2 == 0 else -0.3, 0, 0), 0.05)
	t.tween_property(_face, "position", base, 0.05)


func _win() -> void:
	active = false
	for s in _slams:
		if is_instance_valid(s):
			s.queue_free()
	_slams.clear()
	if _eye_mat:
		_eye_mat.albedo_color = HEALED
		_eye_mat.emission = HEALED
	stage._flash_status("¡El Leviatán se calma y vuelve a las profundidades!", HEALED, 6.0)
	if _face:
		var t := _face.create_tween()
		t.tween_property(_face, "position:y", _face.position.y - 8.0, 2.0).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(2.2).timeout
	if is_instance_valid(stage) and not stage.finished:
		stage._on_goal()


## Coletazo: un remolino avisa en el fondo y la cola sale hasta por encima del agua.
func _spawn_slam(x: float) -> void:
	var slam := Node3D.new()
	slam.position = Vector3(x, 0.5, 0)
	add_child(slam)
	_slams.append(slam)
	var warn := MeshInstance3D.new()
	var wm := TorusMesh.new()
	wm.inner_radius = 0.5
	wm.outer_radius = 0.75
	warn.mesh = wm
	var wmat := _flat(Color(1.0, 0.35, 0.3))
	wmat.emission_enabled = true
	wmat.emission = Color(1.0, 0.25, 0.2)
	warn.material_override = wmat
	warn.position.y = 0.05
	slam.add_child(warn)
	# Marca del aviso también a la altura del agua, para verla nadando
	var warn2 := warn.duplicate() as MeshInstance3D
	warn2.position.y = maxf(_surface(x) - 0.5, 0.05)
	slam.add_child(warn2)
	var h := _slam_top - 0.5
	var tail := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.2
	tm.bottom_radius = SLAM_WIDTH * 0.5
	tm.height = h
	tail.mesh = tm
	tail.position.y = h * 0.5
	tail.material_override = _flat(SCALE_COL.lightened(0.15))
	tail.scale = Vector3(1, 0.01, 1)
	slam.add_child(tail)
	var t := slam.create_tween()
	t.tween_property(warn, "rotation:y", TAU * 2.0, SLAM_WARN)
	t.parallel().tween_property(warn2, "rotation:y", TAU * 2.0, SLAM_WARN)
	t.tween_callback(func() -> void:
		warn.visible = false
		warn2.visible = false
		_add_hazard(slam, Vector3(0, h * 0.5, 0), Vector3(SLAM_WIDTH * 0.8, h, 1.0)))
	t.tween_property(tail, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(SLAM_UP)
	t.tween_property(tail, "scale", Vector3(1, 0.01, 1), 0.25)
	t.tween_callback(func() -> void:
		_slams.erase(slam)
		slam.queue_free())


func _add_hazard(parent: Node3D, offset: Vector3, size: Vector3) -> void:
	var area := Area3D.new()
	area.collision_layer = TimeManager.bit(TimeManager.LAYER_HAZARD_SHARED)
	area.collision_mask = 0
	area.monitoring = false
	area.position = offset
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	area.add_child(cs)
	parent.add_child(area)


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.7
	return m

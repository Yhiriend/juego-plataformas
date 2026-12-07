class_name Tide
extends Node3D
## Cosas del Mundo 2 que dependen del agua. Las crea LevelBuilder al leer el mapa:
##   B  barril amarrado (varios seguidos = una balsa): flota en la superficie del agua de la época;
##      si el agua está más baja que su sitio, se apoya en el suelo. Sube y baja (solo en vertical) al
##      cambiar de época y lleva encima a Lía: un ascensor de marea.
##   m  medusa: peligro del Presente que flota en el agua (varias seguidas = una, en su centro).
##      En el Pasado no está. No deja nadar entre balsas: solo se cruza por encima.
##   > <  corriente del PRESENTE (empuja a la derecha / izquierda en el agua; más que nadar)
##   ) (  corriente del PASADO
##   A    surtidor del PRESENTE: empuja hacia arriba, dentro y fuera del agua
##   U    surtidor del PASADO
##   Cada corriente solo existe en su época: cambiar de época es la forma de salir de una.

const RAFT_SPEED := 6.0
const FLOAT_DRAFT := 0.2        # el centro de la balsa queda bajo la superficie (asoma 0,3)
const MEDUSA_RADIUS := 0.45
const MEDUSA_BOB := 0.2
const MEDUSA_PERIOD := 2.4
const WOOD := Color(0.55, 0.36, 0.2)
const HOOP := Color(0.3, 0.3, 0.32)
const JELLY := Color(1.0, 0.45, 0.75, 0.7)
const CURRENT_COLORS := [Color(0.55, 0.85, 1.0), Color(1.0, 0.72, 0.35)]   # índice = época

var _currents := {}             # Vector2i(col, fila) -> {dir: Vector2, era}
var _arrows: Array = []         # {node, base, dir, era, phase}
var _strips: Array = []         # {mesh, era}

var level: LevelBuilder
var levels := [-INF, -INF]      # superficie del agua por época (la pone el stage)
var water: Water                # con esclusas, el agua depende de la columna
var _rafts: Array = []          # {body, x, half, rest, snap}
var _medusas: Array = []        # {node, base}
var _t := 0.0


func _init(builder: LevelBuilder) -> void:
	level = builder


func _ready() -> void:
	TimeManager.era_changed.connect(func(_e: int) -> void: _apply_era())
	_apply_era()


func has_any() -> bool:
	return not (_rafts.is_empty() and _medusas.is_empty() and _currents.is_empty())


# --- Corrientes -----------------------------------------------------------------

func add_current(center: Vector3, length: int, dir: Vector2, era: int) -> void:
	var col0 := roundi(center.x - length * 0.5 + 0.5)
	var row := roundi(center.y)
	var color: Color = CURRENT_COLORS[era]
	var strip := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(length, 1.0, 0.05)
	strip.mesh = bm
	strip.position = Vector3(center.x, center.y, -0.7)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(color, 0.18)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strip.material_override = sm
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strip)
	_strips.append({"mesh": strip, "mat": sm, "era": era})
	for i in length:
		var c := Vector2i(col0 + i, row)
		_currents[c] = {"dir": dir, "era": era}
		var l := Label3D.new()
		l.text = "^" if dir.y > 0.0 else (">" if dir.x > 0.0 else "<")
		l.font_size = 140
		l.pixel_size = 0.006
		l.outline_size = 8
		l.modulate = color
		l.position = Vector3(c.x, c.y, 0.6)
		add_child(l)
		_arrows.append({"node": l, "base": Vector3(c.x, c.y, 0.6), "dir": dir, "era": era, "phase": randf()})


## Empuje de la corriente en el punto `p` para la época `era` (Vector2.ZERO si no hay).
func current_at(p: Vector3, era: int) -> Vector2:
	var c: Dictionary = _currents.get(Vector2i(roundi(p.x), roundi(p.y)), {})
	if c.is_empty() or c["era"] != era:
		return Vector2.ZERO
	return c["dir"]


# --- Barriles ------------------------------------------------------------------

func add_raft(center: Vector3, length: int) -> void:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = true
	body.collision_layer = TimeManager.bit(TimeManager.LAYER_SHARED)
	body.collision_mask = 0
	body.position = center
	body.set_meta("raft", true)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, 1.0, 1.0)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	var wood := _mat(WOOD)
	var hoop := _mat(HOOP)
	for i in length:
		var x := -length * 0.5 + 0.5 + i
		var barrel := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.42
		cm.bottom_radius = 0.42
		cm.height = 1.7
		barrel.mesh = cm
		barrel.rotation.x = PI * 0.5
		barrel.position = Vector3(x, 0, 0)
		barrel.material_override = wood
		body.add_child(barrel)
		for z in [-0.55, 0.55]:
			var ring := MeshInstance3D.new()
			var rm := CylinderMesh.new()
			rm.top_radius = 0.45
			rm.bottom_radius = 0.45
			rm.height = 0.1
			ring.mesh = rm
			ring.rotation.x = PI * 0.5
			ring.position = Vector3(x, 0, z)
			ring.material_override = hoop
			body.add_child(ring)
	# Tabla encima para que se lea como balsa
	var plank := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(length - 0.05, 0.1, 1.5)
	plank.mesh = pm
	plank.position.y = 0.45
	plank.material_override = _mat(WOOD.lightened(0.2))
	body.add_child(plank)
	_rafts.append({"body": body, "x": center.x, "half": length * 0.5, "rest": INF, "snap": true})


## Altura a la que quiere estar la balsa en la época `era`.
func raft_target(i: int, era: int) -> float:
	var r: Dictionary = _rafts[i]
	var surf: float = water.surface_at(r["x"], era) if water != null else float(levels[era])
	return maxf(float(r["rest"]), surf - FLOAT_DRAFT)


func raft_positions() -> Array:
	var out := []
	for r in _rafts:
		out.append((r["body"] as Node3D).position)
	return out


## Centro de la balsa apoyada en el suelo compartido bajo ella.
func _find_rest(r: Dictionary) -> float:
	var body: AnimatableBody3D = r["body"]
	var from: Vector3 = body.position
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -40, 0))
	q.collision_mask = TimeManager.bit(TimeManager.LAYER_SHARED)
	q.exclude = [body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit["position"].y + 0.5) if hit else from.y


func _physics_process(delta: float) -> void:
	_t += delta
	for i in _rafts.size():
		var r: Dictionary = _rafts[i]
		var body: AnimatableBody3D = r["body"]
		if r["rest"] == INF:
			r["rest"] = _find_rest(r)
		var target := raft_target(i, TimeManager.era)
		if r["snap"]:
			body.position.y = target
			r["snap"] = false
		else:
			body.position.y = move_toward(body.position.y, target, RAFT_SPEED * delta)
	if not _arrows.is_empty():
		for a in _arrows:
			var k: float = fmod(_t * 1.6 + float(a["phase"]), 1.0)
			var d: Vector2 = a["dir"]
			var n: Label3D = a["node"]
			n.position = (a["base"] as Vector3) + Vector3(d.x, d.y, 0) * (k - 0.5) * 0.8
	var bob := sin(_t * TAU / MEDUSA_PERIOD) * MEDUSA_BOB
	for m in _medusas:
		(m["node"] as Node3D).position.y = float(m["base"]) + bob


## Tras morir, las balsas se colocan al momento en la época del checkpoint.
func reset() -> void:
	for r in _rafts:
		r["snap"] = true


# --- Medusas -------------------------------------------------------------------

func add_medusa(center: Vector3) -> void:
	var node := Node3D.new()
	node.position = center
	add_child(node)
	var mat := _mat(JELLY)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.9, 0.3, 0.6) * 0.5
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = MEDUSA_RADIUS
	sm.height = MEDUSA_RADIUS * 1.4
	dome.mesh = sm
	dome.position.y = 0.1
	dome.material_override = mat
	node.add_child(dome)
	for i in 4:
		var t := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.01
		cm.height = 0.55
		t.mesh = cm
		t.position = Vector3(-0.24 + i * 0.16, -0.3, 0)
		t.material_override = mat
		node.add_child(t)
	var area := Area3D.new()
	area.collision_layer = TimeManager.bit(TimeManager.LAYER_HAZARD_PRESENT)
	area.collision_mask = 0
	area.monitoring = false
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = MEDUSA_RADIUS
	cs.shape = sh
	area.add_child(cs)
	node.add_child(area)
	_medusas.append({"node": node, "base": center.y})


func _apply_era() -> void:
	var present := TimeManager.era == TimeManager.Era.PRESENT
	for m in _medusas:
		(m["node"] as Node3D).visible = present
	# Corrientes: las de la otra época se ven apenas (fantasma)
	for a in _arrows:
		var on: bool = a["era"] == TimeManager.era
		var l: Label3D = a["node"]
		l.modulate.a = 0.9 if on else 0.12
		l.outline_modulate.a = 1.0 if on else 0.0
	for s in _strips:
		(s["mat"] as StandardMaterial3D).albedo_color.a = 0.18 if s["era"] == TimeManager.era else 0.04


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m

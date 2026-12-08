class_name Belts
extends Node3D
## Cintas transportadoras de la fábrica (Mundo 3): `}` lleva hacia la derecha y `{` hacia la
## izquierda. Son bloques sólidos (capa compartida); Lía, de pie encima, se desplaza con ellas
## (Player._belt_speed lee la meta "belt" del suelo). El eco no: repite lo que grabó.

const SPEED := 3.0
const SLAT_GAP := 0.5
const COL_BASE := Color(0.22, 0.22, 0.25)
const COL_SLAT := Color(0.95, 0.75, 0.2)

var level: LevelBuilder
var _runs: Array = []   # {slats: Array[Node3D], x0, x1, dir}
var _t := 0.0


func _init(builder: LevelBuilder) -> void:
	level = builder
	name = "Belts"


func add(center: Vector3, length: int, dir: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = TimeManager.bit(TimeManager.LAYER_SHARED)
	body.collision_mask = 0
	body.position = center
	body.set_meta("belt", dir * SPEED)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, 1.0, 1.0)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(length, 0.96, LevelBuilder.DEPTH * 0.9)
	base.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = COL_BASE
	m.metallic = 0.5
	m.roughness = 0.5
	base.material_override = m
	body.add_child(base)
	# Rodillos en las puntas
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.5, 0.5, 0.55)
	rm.metallic = 0.8
	for sx in [-1.0, 1.0]:
		var r := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.48
		cm.bottom_radius = 0.48
		cm.height = LevelBuilder.DEPTH * 0.92
		r.mesh = cm
		r.rotation.x = PI * 0.5
		r.position = Vector3(sx * (length * 0.5 - 0.45), 0, 0)
		r.material_override = rm
		body.add_child(r)
	# Listones que avanzan por encima: muestran hacia dónde lleva la cinta
	var sm := StandardMaterial3D.new()
	sm.albedo_color = COL_SLAT
	sm.emission_enabled = true
	sm.emission = COL_SLAT * 0.25
	var slats: Array[Node3D] = []
	var count := int(length / SLAT_GAP)
	for i in count:
		var s := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.12, 0.06, LevelBuilder.DEPTH * 0.86)
		s.mesh = b
		s.material_override = sm
		s.position.y = 0.5
		body.add_child(s)
		slats.append(s)
	_runs.append({"slats": slats, "half": length * 0.5, "dir": dir, "len": float(count) * SLAT_GAP})


func _process(delta: float) -> void:
	_t += delta * SPEED
	for r in _runs:
		var slats: Array = r["slats"]
		var span: float = r["len"]
		for i in slats.size():
			var off := fposmod(i * SLAT_GAP + _t * float(r["dir"]), span)
			(slats[i] as Node3D).position.x = -float(r["half"]) + 0.25 + off * (2.0 * float(r["half"]) - 0.5) / span

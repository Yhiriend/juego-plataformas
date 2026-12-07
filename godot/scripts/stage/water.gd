class_name Water
extends Node3D
## Agua del Mundo 2 (directiva `@agua <presente> <pasado>`): la altura de la superficie en cada
## época. En el Presente la ciudad está sumergida (agua alta); en el Pasado la aldea está seca.
## La física del nado está en Player; aquí se dibuja: el agua de la época actual y, en línea
## discontinua, la marca de la otra época (para saber hasta dónde llegará al cambiar).
##
## Esclusas (`@esclusa_<q|w|e> <col0> <col1>`): una franja de columnas con su propia agua. Su canal
## (palanca j k l o botón q w e) la CIERRA, y cerrada guarda el agua de la época en que se cerró:
## ya no cambia con la época. Abierta, sigue a la época como el resto.

const COLOR := Color(0.18, 0.5, 0.78, 0.38)
const SURFACE := Color(0.55, 0.85, 1.0, 0.55)
const MARK := Color(1.0, 1.0, 1.0, 0.5)
const GATE := Color(0.42, 0.4, 0.38)
const DEPTH := 2.2
const SPEED := 22.0    # unidades/s al subir o bajar la superficie (cambio de época casi inmediato)

var levels := [-INF, -INF]   # índice = TimeManager.Era
var builder: LevelBuilder    # para leer los canales de las esclusas
var locks: Array = []        # {x0, x1, ch, closed, level, gate, stripe}
var _segs: Array = []        # {a, b, lock, body, top, mark, h}
var _floor := -6.0
var _snap := true


func setup(present: float, past: float, x0: float, x1: float, lock_specs: Array = [], b: LevelBuilder = null) -> void:
	levels = [present, past]
	builder = b
	for spec in lock_specs:   # [col0, col1, canal]
		locks.append({"x0": float(spec[0]) - 0.5, "x1": float(spec[1]) + 0.5, "ch": int(spec[2]),
			"closed": false, "level": 0.0})
	# Tramos de agua: fuera de las esclusas y una por esclusa
	var cuts := [x0 - 6.0, x1 + 6.0]
	for l in locks:
		cuts.append(l["x0"])
		cuts.append(l["x1"])
	cuts.sort()
	for i in cuts.size() - 1:
		var a: float = cuts[i]
		var bb: float = cuts[i + 1]
		if bb - a < 0.01:
			continue
		_segs.append(_make_seg(a, bb, _lock_at((a + bb) * 0.5)))
	for i in locks.size():
		_make_gates(i)
	_apply(0.0)


func _make_seg(a: float, b: float, lock: int) -> Dictionary:
	var w := b - a
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, 1.0, DEPTH)
	body.mesh = bm
	body.material_override = _mat(COLOR)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body)
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(w, 0.06, DEPTH)
	top.mesh = tm
	top.material_override = _mat(SURFACE)
	add_child(top)
	var mark := Node3D.new()
	add_child(mark)
	var dash := BoxMesh.new()
	dash.size = Vector3(0.6, 0.06, 0.1)
	var dm := _mat(MARK)
	var x := a + 0.4
	while x < b - 0.3:
		var d := MeshInstance3D.new()
		d.mesh = dash
		d.material_override = dm
		d.position = Vector3(x, 0, DEPTH * 0.5 + 0.05)
		mark.add_child(d)
		x += 1.2
	return {"a": a, "b": b, "lock": lock, "body": body, "top": top, "mark": mark, "h": 0.0}


## Compuertas: dos postes en los bordes de la esclusa y una hoja que baja al cerrarla.
func _make_gates(i: int) -> void:
	var l: Dictionary = locks[i]
	var hi: float = maxf(levels[0], levels[1]) + 0.6
	var color: Color = LevelBuilder.CHANNEL_COLORS[l["ch"]]
	var leaves := []
	for x in [l["x0"], l["x1"]]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.25, hi - _floor, 0.25)
		post.mesh = pm
		post.position = Vector3(x, (hi + _floor) * 0.5, -DEPTH * 0.5 - 0.1)
		post.material_override = _solid(GATE)
		add_child(post)
		var cap := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.35, 0.18, 0.35)
		cap.mesh = cm
		cap.position = Vector3(x, hi, -DEPTH * 0.5 - 0.1)
		var capm := _solid(color)
		capm.emission_enabled = true
		capm.emission = color * 0.5
		cap.material_override = capm
		add_child(cap)
		var leaf := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.14, hi - _floor, DEPTH * 0.9)
		leaf.mesh = lm
		var leafm := _mat(Color(color.lerp(GATE, 0.5), 0.45))
		leaf.material_override = leafm
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaf.position = Vector3(x, (hi + _floor) * 0.5, 0)
		leaf.visible = false
		add_child(leaf)
		leaves.append(leaf)
	l["leaves"] = leaves


func _lock_at(x: float) -> int:
	for i in locks.size():
		if x >= locks[i]["x0"] and x <= locks[i]["x1"]:
			return i
	return -1


## Superficie del agua en la columna `x` para la época `era`.
func surface_at(x: float, era: int) -> float:
	var i := _lock_at(x)
	if i >= 0 and locks[i]["closed"]:
		return locks[i]["level"]
	return levels[era]


func surface(era: int) -> float:
	return levels[era]


func is_closed(i: int) -> bool:
	return locks[i]["closed"]


func _physics_process(_delta: float) -> void:
	if builder == null:
		return
	for l in locks:
		var on := builder._plate_on(l["ch"])
		if on and not l["closed"]:
			l["closed"] = true
			l["level"] = levels[TimeManager.era]   # guarda el agua de la época en que se cierra
			_gate_fx(l, true)
		elif not on and l["closed"]:
			l["closed"] = false
			_gate_fx(l, false)


func _gate_fx(l: Dictionary, closed: bool) -> void:
	for leaf in l["leaves"]:
		(leaf as Node3D).visible = closed


func _process(delta: float) -> void:
	_apply(delta)


func _apply(delta: float) -> void:
	var era := TimeManager.era
	for s in _segs:
		var x: float = (s["a"] + s["b"]) * 0.5
		var target := surface_at(x, era)
		var h: float = s["h"]
		if _snap or target <= _floor or h <= _floor:
			h = target
		else:
			h = move_toward(h, target, SPEED * delta)
		s["h"] = h
		_set_height(s, h)
		# Marca de la otra época (no en una esclusa cerrada: allí el agua ya no cambia)
		var other: float = levels[1 - era]
		var mark: Node3D = s["mark"]
		var lk: int = s["lock"]
		mark.visible = other > _floor and (lk < 0 or not locks[lk]["closed"])
		mark.position = Vector3(0, other, 0)
	_snap = false


## Coloca la superficie del tramo a la altura `h` (el cuerpo del agua va del fondo hasta ella).
func _set_height(s: Dictionary, h: float) -> void:
	var cx: float = (s["a"] + s["b"]) * 0.5
	var top := maxf(h, _floor + 0.01)
	var body: MeshInstance3D = s["body"]
	var tp: MeshInstance3D = s["top"]
	body.visible = h > _floor
	tp.visible = h > _floor
	body.scale = Vector3(1, top - _floor, 1)
	body.position = Vector3(cx, (_floor + top) * 0.5, 0)
	tp.position = Vector3(cx, top, 0)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _solid(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	m.metallic = 0.4
	return m

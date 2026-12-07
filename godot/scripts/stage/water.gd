class_name Water
extends Node3D
## Agua del Mundo 2 (directiva `@agua <presente> <pasado>`): la altura de la superficie en cada
## época. En el Presente la ciudad está sumergida (agua alta); en el Pasado la aldea está seca.
## La física del nado está en Player; aquí solo se dibuja: el agua de la época actual y, en
## línea discontinua, la marca de la otra época (para saber hasta dónde llegará al cambiar).

const COLOR := Color(0.18, 0.5, 0.78, 0.38)
const SURFACE := Color(0.55, 0.85, 1.0, 0.55)
const MARK := Color(1.0, 1.0, 1.0, 0.5)
const DEPTH := 2.2
const TWEEN := 0.35

var levels := [-INF, -INF]   # índice = TimeManager.Era
var _body: MeshInstance3D
var _top: MeshInstance3D
var _mark: Node3D
var _x0 := 0.0
var _x1 := 0.0
var _floor := -6.0


func setup(present: float, past: float, x0: float, x1: float) -> void:
	levels = [present, past]
	_x0 = x0 - 6.0
	_x1 = x1 + 6.0
	var w := _x1 - _x0
	_body = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, 1.0, DEPTH)
	_body.mesh = bm
	_body.material_override = _mat(COLOR)
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_body)
	_top = MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(w, 0.06, DEPTH)
	_top.mesh = tm
	_top.material_override = _mat(SURFACE)
	add_child(_top)
	# Marca de la otra época: trazos cortos a lo largo del nivel
	_mark = Node3D.new()
	add_child(_mark)
	var dash := BoxMesh.new()
	dash.size = Vector3(0.6, 0.06, 0.1)
	var dm := _mat(MARK)
	var x := _x0
	while x < _x1:
		var d := MeshInstance3D.new()
		d.mesh = dash
		d.material_override = dm
		d.position = Vector3(x, 0, DEPTH * 0.5 + 0.05)
		_mark.add_child(d)
		x += 1.2
	TimeManager.era_changed.connect(_on_era)
	_set_height(levels[TimeManager.era])
	_place_mark(TimeManager.era)


func surface(era: int) -> float:
	return levels[era]


func _on_era(era: int) -> void:
	var t := create_tween()
	var from: float = _top.position.y
	t.tween_method(_set_height, from, float(levels[era]), TWEEN).set_trans(Tween.TRANS_SINE)
	_place_mark(era)


func _place_mark(era: int) -> void:
	var other: float = levels[1 - era]
	_mark.visible = other > -INF and other > _floor
	_mark.position = Vector3(0, other, 0)


## Coloca la superficie a la altura `h` (el cuerpo del agua va del fondo hasta ella).
func _set_height(h: float) -> void:
	var cx := (_x0 + _x1) * 0.5
	var top := maxf(h, _floor + 0.01)
	_body.visible = h > _floor
	_top.visible = h > _floor
	_body.scale = Vector3(1, top - _floor, 1)
	_body.position = Vector3(cx, (_floor + top) * 0.5, 0)
	_top.position = Vector3(cx, top, 0)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

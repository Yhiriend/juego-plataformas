class_name Echo
extends AnimatableBody3D
## Eco: repite en bucle los movimientos grabados de Lía.
## Existe "fuera del tiempo" (en ambas épocas), pisa botones y sirve de plataforma.

const START_PAUSE := 0.35
const END_PAUSE := 0.7
const COLOR := Color(0.45, 0.75, 1.0)

var frames: Array = []
var color := COLOR   # en coop: el color de la época de quien lo grabó
var era := -1        # época en que se grabó: solo pisa botones de esa época (-1 = todos)
var _i := 0
var _pause := START_PAUSE
var _mat: StandardMaterial3D
var _visual: Node3D
var _shape: CollisionShape3D


func setup(recorded: Array, c := COLOR, recorded_era := -1) -> void:
	frames = recorded
	color = c
	era = recorded_era


func _ready() -> void:
	add_to_group("echo")
	collision_layer = TimeManager.bit(TimeManager.LAYER_ECHO)
	collision_mask = 0
	sync_to_physics = true

	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.66, Player.HEIGHT, 0.8)
	_shape.shape = box
	_shape.position.y = Player.HEIGHT * 0.5
	add_child(_shape)

	_visual = Node3D.new()
	_visual.position.y = Player.HEIGHT * 0.5
	add_child(_visual)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(color, 0.55)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.emission_enabled = true
	_mat.emission = color * 0.6
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = Player.RADIUS
	cap.height = Player.HEIGHT
	mi.mesh = cap
	mi.material_override = _mat
	_visual.add_child(mi)
	var visor := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(0.18, 0.16, 0.4)
	visor.mesh = vm
	visor.position = Vector3(0.28, 0.38, 0)
	visor.material_override = _mat
	_visual.add_child(visor)

	_teleport_to_start()


func _physics_process(delta: float) -> void:
	if frames.is_empty():
		return
	if _pause > 0.0:
		_pause -= delta
		if _pause <= 0.0 and _i >= frames.size():
			_teleport_to_start()
		return
	var f: Dictionary = frames[_i]
	global_position = f["pos"]
	_visual.scale.x = f["facing"]
	_i += 1
	if _i >= frames.size():
		_pause = END_PAUSE
		var t := create_tween()
		t.tween_interval(END_PAUSE * 0.5)
		t.tween_property(_mat, "albedo_color:a", 0.0, END_PAUSE * 0.5)


## Salta al inicio sin colisión, para no lanzar a quien esté encima.
func _teleport_to_start() -> void:
	_shape.disabled = true
	sync_to_physics = false
	global_position = frames[0]["pos"]
	_visual.scale.x = frames[0]["facing"]
	_i = 0
	_pause = START_PAUSE
	_mat.albedo_color.a = 0.0
	create_tween().tween_property(_mat, "albedo_color:a", 0.55, START_PAUSE)
	_enable_later.call_deferred()


func _enable_later() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	sync_to_physics = true
	_shape.disabled = false

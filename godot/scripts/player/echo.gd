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
var _model: Node3D
var _anim: AnimationPlayer
var _last_pos := Vector3.ZERO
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
	_model = Art.character("character-oozi")
	_model.scale = Vector3.ONE * Player.MODEL_SCALE
	_model.position.y = -Player.HEIGHT * 0.5
	_model.rotation.y = deg_to_rad(60)
	_visual.add_child(_model)
	Art.set_override(_model, _mat)
	_anim = Art.anim_player(_model)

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
	_animate(delta)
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


## Animación según cuánto se movió desde el último fotograma.
func _animate(delta: float) -> void:
	if _anim == null or delta <= 0.0:
		return
	var v := (global_position - _last_pos) / delta
	_last_pos = global_position
	var a := "idle"
	if absf(v.y) > 1.5:
		a = "jump" if v.y > 0.0 else "fall"
	elif absf(v.x) > 5.0:
		a = "sprint"
	elif absf(v.x) > 0.4:
		a = "walk"
	if _anim.current_animation != a and _anim.has_animation(a):
		_anim.play(a, 0.12)

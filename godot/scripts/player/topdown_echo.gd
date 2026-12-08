class_name TopDownEcho
extends Node3D
## Eco en vista cenital (stages con `@modo topdown` y `@ecos`): repite en bucle el camino
## grabado de Lía. No es sólido (se le atraviesa); pisa botones. Mismo ritmo que el eco lateral:
## aparece en el punto de partida, 0,35 s quieto; al acabar, 0,7 s y vuelve a empezar.

var frames: Array = []   # {pos, rot}
var _i := 0
var _pause := Echo.START_PAUSE
var _mat: StandardMaterial3D
var _visual: Node3D
var _anim: AnimationPlayer
var _last_pos := Vector3.ZERO


func setup(recorded: Array) -> void:
	frames = recorded


func _ready() -> void:
	add_to_group("echo")
	_visual = Node3D.new()
	add_child(_visual)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(Echo.COLOR, 0.55)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.emission_enabled = true
	_mat.emission = Echo.COLOR * 0.6
	var model := Art.character("character-oozi")
	model.scale = Vector3.ONE * TopDownPlayer.HEIGHT / 0.907
	model.rotation.y = PI
	_visual.add_child(model)
	Art.set_override(model, _mat)
	_anim = Art.anim_player(model)
	_to_start()


func _physics_process(delta: float) -> void:
	if frames.is_empty():
		return
	if _pause > 0.0:
		_pause -= delta
		if _pause <= 0.0 and _i >= frames.size():
			_to_start()
		return
	var f: Dictionary = frames[_i]
	global_position = f["pos"]
	_visual.rotation.y = f["rot"]
	if _anim and delta > 0.0:
		var want := "walk" if (global_position - _last_pos).length() / delta > 0.5 else "idle"
		if _anim.current_animation != want:
			_anim.play(want, 0.12)
	_last_pos = global_position
	_i += 1
	if _i >= frames.size():
		_pause = Echo.END_PAUSE
		var t := create_tween()
		t.tween_interval(Echo.END_PAUSE * 0.5)
		t.tween_property(_mat, "albedo_color:a", 0.0, Echo.END_PAUSE * 0.5)


func _to_start() -> void:
	global_position = frames[0]["pos"]
	_last_pos = global_position
	_visual.rotation.y = frames[0]["rot"]
	_i = 0
	_pause = Echo.START_PAUSE
	_mat.albedo_color.a = 0.0
	create_tween().tween_property(_mat, "albedo_color:a", 0.55, Echo.START_PAUSE)

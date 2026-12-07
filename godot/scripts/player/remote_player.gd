class_name RemotePlayer
extends Node3D
## La Lía del otro teléfono (cooperativo). Vive en la otra época: NO se ve (las Lías no se
## ven entre sí; solo sus señales y sus ecos). Se sigue su posición para no cerrar puertas
## encima de ella y para la reconexión. `show_body` la dibuja como fantasma (depuración).

const FLAG_DEAD := 1
const FLAG_REWINDING := 2

const ERA_COLOR := {
	TimeManager.Era.PRESENT: Color(0.25, 0.45, 1.0),
	TimeManager.Era.PAST: Color(1.0, 0.6, 0.15),
}

var era: int = TimeManager.Era.PAST
var facing := 1.0
var dead := false
var has_state := false
var show_body := false

var _target := Vector3.ZERO
var _visual: Node3D
var _model: Node3D
var _anim: AnimationPlayer
var _last_pos := Vector3.ZERO
var _mat: StandardMaterial3D


func _ready() -> void:
	var c: Color = ERA_COLOR[era]
	_visual = Node3D.new()
	_visual.position.y = Player.HEIGHT * 0.5
	add_child(_visual)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(c, 0.85)
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.emission_enabled = true
	_mat.emission = c * 0.7
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Siempre visible: suele estar "dentro" de bloques que para ella no existen
	_mat.no_depth_test = true
	_mat.render_priority = 10
	_mat.disable_fog = true
	_model = Art.character("character-ooli")
	_model.scale = Vector3.ONE * Player.MODEL_SCALE
	_model.position.y = -Player.HEIGHT * 0.5
	_model.rotation.y = deg_to_rad(60)
	_visual.add_child(_model)
	Art.set_override(_model, _mat)
	_anim = Art.anim_player(_model)

	visible = false
	_visual.visible = show_body


func apply_state(pos: Vector3, f: float, flags: int) -> void:
	_target = pos
	facing = f
	dead = flags & FLAG_DEAD != 0
	if not has_state:
		has_state = true
		global_position = pos
		visible = true
	_visual.visible = show_body and not dead
	var c: Color = ERA_COLOR[era]
	_mat.albedo_color = Color(c.lerp(Color(1, 0.9, 0.6), 0.5), 0.85) if flags & FLAG_REWINDING else Color(c, 0.85)


func _process(delta: float) -> void:
	if not has_state:
		return
	# Si salta mucho (rebobinado, reaparición), se teletransporta
	if global_position.distance_to(_target) > 4.0:
		global_position = _target
	else:
		global_position = global_position.lerp(_target, 1.0 - exp(-18.0 * delta))
	_visual.scale.x = facing
	_animate(delta)


## Posición de los pies (para comprobar puertas y meta).
func feet() -> Vector3:
	return _target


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

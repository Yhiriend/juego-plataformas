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
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = Player.RADIUS
	cap.height = Player.HEIGHT
	body.mesh = cap
	body.material_override = _mat
	_visual.add_child(body)
	var visor := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(0.18, 0.16, 0.4)
	visor.mesh = vm
	visor.position = Vector3(0.28, 0.38, 0)
	visor.material_override = _mat
	_visual.add_child(visor)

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


## Posición de los pies (para comprobar puertas y meta).
func feet() -> Vector3:
	return _target

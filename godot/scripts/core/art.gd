class_name Art
extends RefCounted
## Arte low-poly: modelos del Kenney Platformer Kit (CC0, www.kenney.nl) en assets/kenney/.
## Carga cada modelo una vez y da mallas, materiales teñidos y personajes animados.

const DIR := "res://assets/kenney/"
## Tierra del interior de los bloques (el color de los laterales de block-grass, algo más oscuro).
const DIRT := Color(0.70, 0.40, 0.26)
const LEAVES := Color(0.36, 0.72, 0.40)

static var _scenes := {}
static var _meshes := {}
static var _mats := {}


static func scene(name: String) -> PackedScene:
	if not _scenes.has(name):
		_scenes[name] = load(DIR + name + ".glb")
	return _scenes[name]


static func instance(name: String) -> Node3D:
	return scene(name).instantiate()


## Malla de un modelo. Si tiene varias piezas (p. ej. trap-spikes: base + pinchos),
## las une en una sola malla con su posición relativa.
static func mesh(name: String) -> Mesh:
	if not _meshes.has(name):
		var n := instance(name)
		var parts := n.find_children("*", "MeshInstance3D", true, false)
		var found: Mesh = null
		if parts.size() == 1 and (parts[0] as MeshInstance3D).mesh.get_surface_count() == 1:
			found = (parts[0] as MeshInstance3D).mesh
		elif not parts.is_empty():
			var st := SurfaceTool.new()
			var mat: Material = null
			for c in parts:
				var mi: MeshInstance3D = c
				var xf := Transform3D()
				var node: Node = mi
				while node != n and node is Node3D:
					xf = (node as Node3D).transform * xf
					node = node.get_parent()
				for si in mi.mesh.get_surface_count():
					st.append_from(mi.mesh, si, xf)
					if mat == null:
						mat = mi.mesh.surface_get_material(si)
			found = st.commit()
			found.surface_set_material(0, mat)
		n.free()
		_meshes[name] = found
	return _meshes[name]


## Material original del modelo teñido con `tint` (multiplica la textura).
static func tinted(name: String, tint := Color.WHITE, emission := Color.BLACK) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [name, tint.to_html(), emission.to_html()]
	if not _mats.has(key):
		var base := mesh(name).surface_get_material(0)
		var m: StandardMaterial3D
		if base is StandardMaterial3D:
			m = (base as StandardMaterial3D).duplicate()
		else:
			m = StandardMaterial3D.new()
		m.albedo_color = tint
		if emission != Color.BLACK:
			m.emission_enabled = true
			m.emission = emission
		_mats[key] = m
	return _mats[key]


static func flat(c: Color, roughness := 0.9) -> StandardMaterial3D:
	var key := "flat|%s|%.2f" % [c.to_html(), roughness]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = roughness
		_mats[key] = m
	return _mats[key]


## MeshInstance3D de un modelo, con origen en la base (como los modelos de Kenney).
static func model(name: String, scale := Vector3.ONE, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(name)
	mi.scale = scale
	if mat:
		mi.material_override = mat
	return mi


## Personaje animado (character-oopi, -oozi...). Las animaciones de andar quedan en bucle.
static func character(name: String) -> Node3D:
	var n := instance(name)
	for ap in n.find_children("*", "AnimationPlayer", true, false):
		var player: AnimationPlayer = ap
		for a in ["idle", "walk", "sprint", "fall", "static"]:
			if player.has_animation(a):
				player.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	return n


static func anim_player(n: Node) -> AnimationPlayer:
	var list := n.find_children("*", "AnimationPlayer", true, false)
	return list[0] if not list.is_empty() else null


## Pone `mat` encima (overlay) o en lugar (override) de todas las mallas de `n`.
static func set_overlay(n: Node, mat: Material) -> void:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).material_overlay = mat


static func set_override(n: Node, mat: Material) -> void:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).material_override = mat


## Engranaje dorado (piezas del Gran Reloj): disco con 8 dientes.
static func gear(radius := 0.3, glow := 0.5) -> Node3D:
	var holder := Node3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.82, 0.32)
	m.metallic = 0.75
	m.roughness = 0.35
	m.emission_enabled = true
	m.emission = Color(1.0, 0.65, 0.2) * glow
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = radius * 0.4
	cyl.radial_segments = 16
	disc.mesh = cyl
	disc.rotation.x = deg_to_rad(90)
	disc.material_override = m
	holder.add_child(disc)
	for i in 8:
		var tooth := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(radius * 0.38, radius * 0.4, radius * 0.4)
		tooth.mesh = bm
		var a := TAU * i / 8.0
		tooth.position = Vector3(cos(a), sin(a), 0) * radius * 1.08
		tooth.rotation.z = a
		tooth.material_override = m
		holder.add_child(tooth)
	var hub := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = radius * 0.3
	hm.bottom_radius = radius * 0.3
	hm.height = radius * 0.55
	hub.mesh = hm
	hub.rotation.x = deg_to_rad(90)
	hub.material_override = flat(Color(0.55, 0.38, 0.18), 0.5)
	holder.add_child(hub)
	return holder

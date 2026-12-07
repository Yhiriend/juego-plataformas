@tool
class_name SciBox
extends StyleBox
## Caja de interfaz al estilo "consola de relojería": marco metálico con esquinas cortadas,
## pantalla azul con líneas de escaneo, borde cian y pestañas naranjas arriba y abajo.
## Se dibuja entera con polígonos (sin texturas), así escala a cualquier pantalla.

@export var chamfer := 14.0            ## tamaño del corte de las esquinas
@export var frame_width := 0.0         ## marco metálico exterior (0 = sin marco)
@export var frame_color := Color(0.17, 0.19, 0.23)
@export var frame_edge := Color(0.3, 0.33, 0.38)
@export var fill_top := Color(0.07, 0.24, 0.43)
@export var fill_bottom := Color(0.02, 0.09, 0.19)
@export var border_color := Color(0.27, 0.72, 1.0)
@export var border_width := 2.0
@export var scanlines := true
@export var gloss := true              ## brillo en la mitad superior
@export var tabs := false              ## pestañas naranjas arriba y abajo
@export var side_bolts := false        ## remaches naranjas a los lados
@export var accent := Color(1.0, 0.62, 0.15)


static func chamfered(r: Rect2, k: float) -> PackedVector2Array:
	k = minf(k, minf(r.size.x, r.size.y) * 0.5)
	var a := r.position
	var b := r.end
	return PackedVector2Array([
		Vector2(a.x + k, a.y), Vector2(b.x - k, a.y), Vector2(b.x, a.y + k), Vector2(b.x, b.y - k),
		Vector2(b.x - k, b.y), Vector2(a.x + k, b.y), Vector2(a.x, b.y - k), Vector2(a.x, a.y + k)])


func _draw(ci: RID, rect: Rect2) -> void:
	var rs := RenderingServer
	var inner := rect
	if frame_width > 0.0:
		var outer := chamfered(rect, chamfer + frame_width * 0.5)
		rs.canvas_item_add_polygon(ci, outer, PackedColorArray([frame_color]))
		var edge := outer.duplicate()
		edge.append(outer[0])
		rs.canvas_item_add_polyline(ci, edge, PackedColorArray([frame_edge]), 2.0, true)
		inner = rect.grow(-frame_width)
	# Pantalla con degradado vertical
	var pts := chamfered(inner, chamfer)
	var cols := PackedColorArray()
	for p in pts:
		var t := clampf((p.y - inner.position.y) / maxf(inner.size.y, 1.0), 0.0, 1.0)
		cols.append(fill_top.lerp(fill_bottom, t))
	rs.canvas_item_add_polygon(ci, pts, cols)
	if gloss:
		var g := Rect2(inner.position + Vector2(chamfer * 0.6, 3), Vector2(inner.size.x - chamfer * 1.2, minf(inner.size.y * 0.38, 70.0)))
		rs.canvas_item_add_rect(ci, g, Color(1, 1, 1, 0.045))
	if scanlines:
		var y := inner.position.y + 4.0
		while y < inner.end.y - 3.0:
			var k := chamfer * (1.0 - clampf(minf(y - inner.position.y, inner.end.y - y) / chamfer, 0.0, 1.0))
			rs.canvas_item_add_line(ci, Vector2(inner.position.x + k + 2, y), Vector2(inner.end.x - k - 2, y), Color(1, 1, 1, 0.035), 1.0)
			y += 4.0
	if border_width > 0.0:
		var line := pts.duplicate()
		line.append(pts[0])
		rs.canvas_item_add_polyline(ci, line, PackedColorArray([border_color]), border_width, true)
	if tabs:
		var w := clampf(rect.size.x * 0.28, 40.0, 220.0)
		for top in [true, false]:
			var y0: float = rect.position.y - 4.0 if top else rect.end.y - 4.0
			var tab := Rect2(rect.get_center().x - w * 0.5, y0, w, 8.0)
			rs.canvas_item_add_polygon(ci, chamfered(tab, 4.0), PackedColorArray([accent]))
			rs.canvas_item_add_rect(ci, Rect2(tab.position.x + 8, tab.position.y + 2, tab.size.x - 16, 2), accent.lightened(0.35))
	if side_bolts:
		var h := clampf(rect.size.y * 0.18, 16.0, 60.0)
		for x in [rect.position.x - 3.0, rect.end.x - 3.0]:
			rs.canvas_item_add_polygon(ci, chamfered(Rect2(x, rect.get_center().y - h * 0.5, 6.0, h), 2.0), PackedColorArray([accent]))

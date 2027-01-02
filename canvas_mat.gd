extends Node3D

const RADIUS := 4.55
const TEX_SIZE := 2048

var level:=0
var sponsors=[]
var brand=""

func _ready() -> void:
	_build_canvas()
	_build_mat_graphics()

func _build_canvas() -> void:
	var points := _vertices(RADIUS)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	for i in range(8):
		var a: Vector3 = points[i]
		var b: Vector3 = points[(i + 1) % 8]
		# Clockwise triangle order from above keeps the canvas face aimed upward.
		for p in [Vector3.ZERO, a, b]:
			verts.append(p)
			normals.append(Vector3.UP)
			uvs.append(Vector2(0.5 + p.x / (RADIUS * 2.0), 0.5 + p.z / (RADIUS * 2.0)))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var surface := MeshInstance3D.new()
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.name = "Canvas"
	surface.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_texture = _make_artwork()
	material.albedo_color=Color(["c4bcb1","b3c2d2","bebfc3"][level])
	material.roughness = 0.96
	material.metallic = 0.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.material_override = material
	add_child(surface)

func _make_artwork() -> Texture2D:
	var viewport := SubViewport.new()
	viewport.name = "MatArtwork"
	viewport.size = Vector2i(TEX_SIZE, TEX_SIZE)
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var canvas := Control.new()
	canvas.position = Vector2.ZERO
	canvas.size = Vector2(TEX_SIZE, TEX_SIZE)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport.add_child(canvas)
	var base := TextureRect.new()
	base.texture = _fabric_texture()
	base.size = Vector2(TEX_SIZE, TEX_SIZE)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(base)
	_add_octagon_lines(canvas, Vector2(TEX_SIZE * 0.5, TEX_SIZE * 0.5), 989.0, Color(0.12, 0.16, 0.21, 0.27), 5.0)
	_add_octagon_lines(canvas, Vector2(TEX_SIZE * 0.5, TEX_SIZE * 0.5), 975.0, Color(0.10, 0.13, 0.18, 0.20), 2.0)
	_add_center_graphics(canvas)
	_add_perimeter_sponsors(canvas)
	return viewport.get_texture()

func _fabric_texture() -> Texture2D:
	var image := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color("c4cbd3"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x4c3a21
	# Fine directional fibers with restrained tonal variation, avoiding a tiled pattern.
	for i in range(36000):
		var x := rng.randi_range(0, TEX_SIZE - 1)
		var y := rng.randi_range(0, TEX_SIZE - 1)
		var horizontal := rng.randf() < 0.74
		var len := rng.randi_range(2, 10)
		var shade := rng.randf_range(-0.035, 0.035)
		var fiber := Color(0.77 + shade, 0.80 + shade, 0.84 + shade, 1.0)
		for j in range(len):
			var px := x + (j if horizontal else 0)
			var py := y + (0 if horizontal else j)
			if px < TEX_SIZE and py < TEX_SIZE:
				image.set_pixel(px, py, fiber)
	return ImageTexture.create_from_image(image)

func _add_octagon_lines(parent: Control, center: Vector2, radius: float, color: Color, width: float) -> void:
	for i in range(8):
		var a := _texture_point(i, radius, center)
		var b := _texture_point((i + 1) % 8, radius, center)
		_add_line(parent, a, b, color, width)

func _add_center_graphics(parent: Control) -> void:
	var center := Vector2(TEX_SIZE * 0.5, TEX_SIZE * 0.5)
	_add_circle(parent, center, 244.0, Color(0.70, 0.15, 0.19, 0.86), 10.0)
	_add_circle(parent, center, 265.0, Color(0.12, 0.17, 0.23, 0.25), 3.0)
	_add_circle(parent, center, 450.0, Color(0.12, 0.17, 0.23, 0.19), 3.0)
	# Small red corner ticks frame the prominent central lockup.
	for i in range(8):
		var a := _texture_point(i, 465.0, center)
		var b := _texture_point(i, 485.0, center)
		_add_line(parent, a, b, Color(0.73, 0.17, 0.21, 0.55), 5.0)
	_add_text(parent, ["HFL","NORTHSTAR","APEX"][level], Rect2(420, 820, 1208, 118), 78 if level==1 else 100, Color("#202833"), HORIZONTAL_ALIGNMENT_CENTER, true)
	_add_text(parent, brand, Rect2(485, 938, 1078, 62), 37, Color("#a72f3c"), HORIZONTAL_ALIGNMENT_CENTER, true)
	if level<2: return
	_add_text(parent, "PRESENTED BY RINGFUEL", Rect2(450,1002,1148,42),21,Color("303945"),HORIZONTAL_ALIGNMENT_CENTER,false)
	# Small bespoke fuel sigil: broken ring and diagonal bolt.
	var sigil := center + Vector2(0, 170)
	_add_circle(parent, sigil, 31.0, Color("#a72f3c"), 7.0)
	_add_line(parent, sigil + Vector2(-14, 25), sigil + Vector2(4, -4), Color("#a72f3c"), 7.0)
	_add_line(parent, sigil + Vector2(4, -4), sigil + Vector2(-2, 15), Color("#a72f3c"), 7.0)
	_add_line(parent, sigil + Vector2(-2, 15), sigil + Vector2(15, -20), Color("#a72f3c"), 7.0)

func _add_perimeter_sponsors(parent: Control) -> void:
	var c := Vector2(TEX_SIZE * 0.5, TEX_SIZE * 0.5)
	for i in range(0,8,[4,2,1][level]):
		var a := _texture_point(i, 780.0, c)
		var b := _texture_point((i + 1) % 8, 780.0, c)
		var midpoint := (a + b) * 0.5
		var direction := (b - a).normalized()
		var angle := atan2(direction.y, direction.x)
		# Keep every word upright around the full eight sides.
		if angle > PI * 0.5 or angle < -PI * 0.5:
			angle += PI
		var label := Label.new()
		var slot=int(i/[4,2,1][level])%sponsors.size()
		label.text = sponsors[slot].to_upper()
		label.position = midpoint - Vector2(245, 23)
		label.size = Vector2(490, 46)
		label.pivot_offset = Vector2(245, 23)
		label.rotation = angle
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", [22,30,36][level])
		label.add_theme_color_override("font_color", Color("#303945"))
		label.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.35))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
		parent.add_child(label)
		# Individual vector marks on the same baseline as each sponsor.
		var icon=Node2D.new()
		label.add_child(icon)
		icon.position=Vector2(245-label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x*.5-34,23)
		icon.scale=Vector2.ONE*[.72,.92,1.][level]
		var ink=[Color("9b4524"),Color("1c547b"),Color("bb2334")][level]
		icon.draw.connect(func():
			if slot==0:
				icon.draw_arc(Vector2.ZERO,18,0,TAU,24,ink,5,true)
				icon.draw_polyline(PackedVector2Array([Vector2(5,-23),Vector2(-7,1),Vector2(6,-1),Vector2(-5,23)]),ink,5,true)
			elif slot==1:
				for y in [-7,6]: icon.draw_polyline(PackedVector2Array([Vector2(-19,y),Vector2(-7,y-5),Vector2(7,y+5),Vector2(19,y)]),ink,6,true)
			elif slot==2:
				for j in 3: icon.draw_line(Vector2(-20+j*13,15),Vector2(-8+j*13,-15),ink,8,true)
			else:
				icon.draw_circle(Vector2.ZERO,9,ink)
				icon.draw_arc(Vector2.ZERO,18,-2.,2.8,24,ink,5,true))

func _add_text(parent: Control, text: String, rect: Rect2, size: int, color: Color, align: HorizontalAlignment, bold: bool) -> void:
	var label := Label.new()
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if bold:
		label.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.34))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)

func _add_circle(parent: Control, center: Vector2, radius: float, color: Color, width: float) -> void:
	var line := Line2D.new()
	line.width = width
	line.default_color = color
	line.closed = true
	line.antialiased = true
	var pts := PackedVector2Array()
	for i in range(97):
		var angle := TAU * float(i) / 96.0
		pts.append(center + Vector2(cos(angle), sin(angle)) * radius)
	line.points = pts
	parent.add_child(line)

func _add_line(parent: Control, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var line := Line2D.new()
	line.width = width
	line.default_color = color
	line.antialiased = true
	line.points = PackedVector2Array([a, b])
	parent.add_child(line)

func _vertices(radius: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in range(8):
		var angle := PI / 8.0 + float(i) * PI / 4.0
		points.append(Vector3(cos(angle) * radius, 0.0, sin(angle) * radius))
	return points

func _texture_point(index: int, radius: float, center: Vector2) -> Vector2:
	var angle := PI / 8.0 + float(index) * PI / 4.0
	return center + Vector2(cos(angle), sin(angle)) * radius

func _build_mat_graphics() -> void:
	# Dark double pinstripe inset inside the canvas edge, with a second subtle rail.
	_add_world_octagon_line(4.40, 0.014, Color("#27313d"), 0.028)
	_add_world_octagon_line(4.34, 0.015, Color(0.15, 0.20, 0.27, 0.52), 0.012)

func _add_world_octagon_line(radius: float, y: float, color: Color, width: float) -> void:
	var line := MeshInstance3D.new()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var half := width * 0.5
	for i in range(8):
		var a0 := PI / 8.0 + float(i) * PI / 4.0
		var a1 := PI / 8.0 + float(i + 1) * PI / 4.0
		var ai := Vector3(cos(a0) * (radius - half), y, sin(a0) * (radius - half))
		var ao := Vector3(cos(a0) * (radius + half), y, sin(a0) * (radius + half))
		var bi := Vector3(cos(a1) * (radius - half), y, sin(a1) * (radius - half))
		var bo := Vector3(cos(a1) * (radius + half), y, sin(a1) * (radius + half))
		# Triangle winding faces upward; each octagon side is a narrow canvas strip.
		for p in [ai, bi, bo, ai, bo, ao]:
			verts.append(p)
			normals.append(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	line.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	line.material_override = material
	add_child(line)


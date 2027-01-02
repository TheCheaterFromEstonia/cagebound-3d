extends Node3D

var level:=0
var rows:Array
const TIER_RADII := [5.65, 6.95, 8.35, 10.05, 11.85]
const TIER_HEIGHTS := [0.12, 0.18, 0.95, 1.78, 2.62]
const SEED := 71429

var _rng := RandomNumberGenerator.new()
var _crowd_shader: ShaderMaterial
var show_time := 0.0
var reaction_age := 10.0

func advance(dt: float):
	show_time += dt
	reaction_age += dt
	_crowd_shader.set_shader_parameter("show_time", show_time)
	_crowd_shader.set_shader_parameter("reaction_time", reaction_age)

func react(strength: float):
	reaction_age = 0.0
	_crowd_shader.set_shader_parameter("intensity", clampf(strength*[.42,.77,1.][level],0,1))
	_crowd_shader.set_shader_parameter("reaction_time", reaction_age)

func _ready() -> void:
	_rng.seed = SEED
	rows=[[32,46],[67,90,113],[92,116,132,148,164]][level]
	_crowd_shader = ShaderMaterial.new()
	_crowd_shader.shader = preload("res://spectators.gdshader")
	_build_stadium_bowl()
	if level==2: _build_led_ribbons()
	_build_spectators()
	if level==2: _build_aisles_and_distant_lights()

func _build_stadium_bowl() -> void:
	# Five shadowed seating terraces rise into the roofline behind the cage.
	for tier in range(rows.size()):
		var radius: float = TIER_RADII[tier]
		var y: float = TIER_HEIGHTS[tier] - 0.16
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = radius - 0.58
		torus.outer_radius = radius + 0.58
		torus.rings = 72
		torus.ring_segments = 8
		ring.mesh = torus
		ring.position.y = y
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("11151d")
		mat.roughness = 0.95
		mat.metallic = 0.03
		ring.material_override = mat
		add_child(ring)
		_add_round_band(radius + 0.57, y + 0.075, 0.065, Color("242a33"))
	if level<2: return
	_add_round_band(12.95, 3.28, 0.56, Color("0b0e14"))
	_add_round_band(13.45, 4.08, 0.16, Color("111721"))

func _build_spectators() -> void:
	var records := {
		"torso": [], "head": [], "hair": [], "hat": [], "beard": [], "nose": [],
		"eyes": [], "arms": [], "hands": [], "legs": [], "collar": [], "glasses": [], "lanyard": []
	}
	var torso_mesh := _capsule(0.15, 0.62, 7, 4)
	var head_mesh := _sphere(0.115, 0.25, 9, 6)
	var hair_mesh := _sphere(0.105, 0.13, 9, 5)
	var hat_mesh := _sphere(0.11, 0.085, 10, 5)
	var beard_mesh := _sphere(0.105, 0.15, 8, 5)
	var nose_mesh := _sphere(0.014, 0.026, 6, 4)
	var eye_mesh := _sphere(0.008, 0.007, 6, 4)
	var arm_mesh := _capsule(0.052, 0.304, 6, 3)
	var hand_mesh := _sphere(0.052, 0.095, 6, 4)
	var leg_mesh := _capsule(0.083, 0.48, 6, 3)
	var collar_mesh := _box_mesh(Vector3(0.19, 0.045, 0.13))
	var glasses_mesh := _box_mesh(Vector3(0.19, 0.025, 0.012))
	var lanyard_mesh := _box_mesh(Vector3(0.025, 0.19, 0.012))
	var shirt_palette := [
		Color("171a20"), Color("20242c"), Color("29242a"), Color("17242a"),
		Color("2b2023"), Color("27231e"), Color("1d2630"), Color("292d28"),
		Color("332c26"), Color("22272d"), Color("3a2026"), Color("243241"),
		Color("393429"), Color("3a3b3d"), Color("302a35")
	]
	var hair_palette := [
		Color("111215"), Color("1b1715"), Color("29211d"), Color("332720"),
		Color("211b25"), Color("3a3430"), Color("514941"), Color("66615c")
	]
	var eye_color := Color("101318")

	var index := 0
	for tier in range(rows.size()):
		var seat_count: int = rows[tier]
		var base_r: float = TIER_RADII[tier]
		var base_y: float = TIER_HEIGHTS[tier]
		for seat in range(seat_count):
			# Staggered rows, loose spacing and small radial offsets break the perfect crowd ring.
			var spacing := TAU / float(seat_count)
			var angle := spacing * (float(seat) + (0.5 if tier % 2 == 1 else 0.0)) + _rng.randf_range(-spacing * 0.23, spacing * 0.23)
			var radius := base_r + _rng.randf_range(-0.31, 0.31)
			var world_pos := Vector3(cos(angle) * radius, base_y + _rng.randf_range(-0.035, 0.035), sin(angle) * radius)
			var facing := Basis(Vector3.UP, PI * 0.5 - angle)
			var is_ringside := tier == 0
			var cheering := _rng.randf() < (.07 if level==0 else (.27 if is_ringside else .19))
			var seated := not cheering and _rng.randf() < (0.48 if is_ringside else 0.72)
			var height_scale := _rng.randf_range(0.88, 1.13)
			var width_scale := _rng.randf_range(0.82, 1.18)
			var head_y := 0.81 if seated else (1.03 if cheering else 0.97)
			var torso_y := 0.39 if seated else (0.53 if cheering else 0.48)
			var torso_sy := 0.78 if seated else _rng.randf_range(0.93, 1.12)
			var skin := _skin_tone()
			var shirt: Color = shirt_palette[_rng.randi_range(0, shirt_palette.size() - 1)]
			if _rng.randf() < 0.10:
				shirt = [Color("4a3030"), Color("344451"), Color("4b4332"), Color("4a4b4d")][_rng.randi_range(0, 3)]
			var pants := _clothing_color(shirt, 0.72)
			var hair_color: Color = hair_palette[_rng.randi_range(0, hair_palette.size() - 1)]
			var phase := _rng.randf_range(0.0, TAU)
			var shoulder := torso_y + 0.17
			var custom := Color(fposmod(angle,TAU)/TAU, (world_pos.y+shoulder)/5.0, phase/TAU, 0.0)
			_add_record(records, "collar", collar_mesh,
				_transform(facing, world_pos, Vector3(0, head_y-0.166, 0), Vector3(0.67, 3.25, 0.94)), skin, custom)
			_add_record(records, "torso", torso_mesh,
				_transform(facing, world_pos, Vector3(0, torso_y, 0), Vector3(width_scale, torso_sy * height_scale, _rng.randf_range(0.86, 1.13))), shirt, custom)
			_add_record(records, "head", head_mesh,
				_transform(facing, world_pos, Vector3(0, head_y, -0.005), Vector3(_rng.randf_range(0.9, 1.1), height_scale, _rng.randf_range(0.86, 1.08))), skin, custom)
			_add_record(records, "nose", nose_mesh,
				_transform(facing, world_pos, Vector3(0, head_y - 0.005, -0.106), Vector3.ONE), skin, custom)
			for eye_side in [-1.0, 1.0]:
				_add_record(records, "eyes", eye_mesh,
					_transform(facing, world_pos, Vector3(eye_side * 0.034, head_y + 0.008, -0.101), Vector3.ONE), eye_color, custom)

			# Hair, headwear, and beard are sparse variants instead of a repeated uniform cap.
			var bald := _rng.randf() < 0.11
			var wears_hat := not bald and _rng.randf() < (0.15 if is_ringside else 0.09)
			if wears_hat:
				_add_record(records, "hat", hat_mesh,
					_transform(facing, world_pos, Vector3(0, head_y + 0.112, 0.004), Vector3(_rng.randf_range(0.9, 1.15), 1.0, 1.0)),
					[Color("16191e"), Color("292b30"), Color("3c2a27")][_rng.randi_range(0, 2)], custom)
			else:
				if not bald:
					var hair_scale := Vector3(_rng.randf_range(0.78, 1.15), _rng.randf_range(0.75, 1.2), _rng.randf_range(0.8, 1.12))
					_add_record(records, "hair", hair_mesh,
						_transform(facing, world_pos, Vector3(0, head_y + 0.083, 0.001), hair_scale), hair_color, custom)
			if _rng.randf() < (0.39 if is_ringside else 0.31):
				var beard_scale := Vector3(_rng.randf_range(0.58, 1.04), _rng.randf_range(0.5, 0.9), _rng.randf_range(0.75, 1.1))
				_add_record(records, "beard", beard_mesh,
					_transform(facing, world_pos, Vector3(0, head_y - 0.075, -0.073), beard_scale), hair_color.darkened(0.04), custom)
			if _rng.randf() < 0.105:
				_add_record(records, "glasses", glasses_mesh,
					_transform(facing, world_pos, Vector3(0, head_y + 0.008, -0.094), Vector3.ONE), Color("10151a"), custom)

			# The front row includes suited cornermen and media with discreet badges/lanyards.
			var accent: Color = [Color("b18a51"), Color("8a3840"), Color("75889b"), Color("d0c4a4")][_rng.randi_range(0, 3)]
			if _rng.randf() < (0.31 if is_ringside else 0.08):
				_add_record(records, "collar", collar_mesh,
					_transform(facing, world_pos, Vector3(0, torso_y + 0.218, -0.018), Vector3.ONE), accent, custom)
			if is_ringside and _rng.randf() < 0.27:
				_add_record(records, "lanyard", lanyard_mesh,
					_transform(facing, world_pos, Vector3(0, torso_y + 0.08, -0.102), Vector3.ONE), accent, custom)

			# Legs change between seated rows and standing cheers; some spectators lift one arm.
			for side in [-1.0, 1.0]:
				if seated:
					var knee_angle := -PI * 0.42 + _rng.randf_range(-0.12, 0.12)
					var leg_basis := facing * Basis(Vector3.RIGHT, knee_angle)
					_add_record(records, "legs", leg_mesh,
						Transform3D(leg_basis.scaled(Vector3(0.88, 0.74, 0.88)), world_pos + facing * Vector3(side * 0.105, 0.235, -0.085)), pants, custom)
				else:
					_add_record(records, "legs", leg_mesh,
						_transform(facing, world_pos, Vector3(side * 0.085, 0.19, 0.005), Vector3(0.90, 0.78, 0.88)), pants, custom)
			# The shader rotates each segment around its shoulder or elbow.
			for side in [-1,1]:
				var upper := custom
				upper.a = (2.0 if side<0 else 3.0)/8.0
				var lower := upper
				lower.a += 0.25
				var x := float(side)*0.167
				_add_record(records, "arms", arm_mesh,
					_transform(facing, world_pos, Vector3(x,shoulder-0.11,0), Vector3.ONE), shirt, upper)
				_add_record(records, "arms", arm_mesh,
					_transform(facing, world_pos, Vector3(x,shoulder-0.33,0), Vector3(0.83,1,0.83)), skin, lower)
				_add_record(records, "hands", hand_mesh,
					_transform(facing, world_pos, Vector3(x,shoulder-0.44,0), Vector3.ONE), skin, lower)
			index += 1

	_add_batch("Crowd shirts", torso_mesh, records["torso"])
	_add_batch("Crowd heads", head_mesh, records["head"])
	_add_batch("Crowd hair", hair_mesh, records["hair"])
	_add_batch("Crowd hats", hat_mesh, records["hat"])
	_add_batch("Crowd beards", beard_mesh, records["beard"])
	_add_batch("Crowd noses", nose_mesh, records["nose"])
	_add_batch("Crowd eyes", eye_mesh, records["eyes"])
	_add_batch("Crowd arms", arm_mesh, records["arms"])
	_add_batch("Crowd hands", hand_mesh, records["hands"])
	_add_batch("Crowd legs", leg_mesh, records["legs"])
	_add_batch("Ringside collars", collar_mesh, records["collar"])
	_add_batch("Spectator glasses", glasses_mesh, records["glasses"])
	_add_batch("Ringside lanyards", lanyard_mesh, records["lanyard"])

func _transform(facing: Basis, origin: Vector3, offset: Vector3, scale: Vector3) -> Transform3D:
	return Transform3D(facing.scaled_local(scale), origin + facing * offset)

func _add_record(records: Dictionary, key: String, mesh: Mesh, transform: Transform3D, color: Color, custom: Color) -> void:
	records[key].append({"transform": transform, "color": color, "custom": custom})

func _add_batch(label: String, mesh: Mesh, people: Array) -> void:
	if people.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = people.size()
	for i in range(people.size()):
		var record: Dictionary = people[i]
		multimesh.set_instance_transform(i, record["transform"])
		multimesh.set_instance_color(i, record["color"])
		multimesh.set_instance_custom_data(i, record["custom"])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = multimesh
	node.extra_cull_margin = 1.15
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = _crowd_shader
	add_child(node)

func _skin_tone() -> Color:
	var tones := [
		Color("563e33"), Color("674b3e"), Color("765544"), Color("88664e"),
		Color("9a765c"), Color("ad896b"), Color("be9878"), Color("d0ac8d"),
		Color("e0bc99"), Color("7e7163"), Color("a07965"), Color("49372f")
	]
	var tone: Color = tones[_rng.randi_range(0, tones.size() - 1)]
	return tone.lightened(_rng.randf_range(0.0, 0.065))

func _clothing_color(source: Color, factor: float) -> Color:
	return Color(source.r * factor, source.g * factor, source.b * factor, 1.0)

func _build_led_ribbons() -> void:
	# Narrow, low energy ribbons retain atmosphere without competing with fighters.
	for ribbon in [[8.85, 1.53, "#c11233"], [8.85, 1.60, "#ffb938"], [12.2, 2.72, "#435771"], [13.35, 3.58, "#624640"]]:
		var band := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = float(ribbon[0]) - 0.019
		torus.outer_radius = float(ribbon[0]) + 0.019
		torus.rings = 96
		torus.ring_segments = 5
		band.mesh = torus
		band.position.y = float(ribbon[1])
		var led := StandardMaterial3D.new()
		led.albedo_color = Color(String(ribbon[2]))
		led.emission_enabled = true
		led.emission = Color(String(ribbon[2]))
		led.emission_energy_multiplier = 0.27
		led.roughness = 0.65
		band.material_override = led
		add_child(band)
	for i in range(8):
		var angle := TAU * float(i) / 8.0 + PI / 8.0
		var position := Vector3(cos(angle) * 12.25, 2.84, sin(angle) * 12.25)
		var sign := Label3D.new()
		sign.text = "CAGEBOUND  /  LIVE"
		sign.font_size = 23
		sign.pixel_size = 0.0048
		sign.modulate = Color("8994a1")
		sign.outline_size = 3
		sign.outline_modulate = Color("0b0d12")
		sign.position = position
		sign.look_at_from_position(position, Vector3(0, position.y, 0), Vector3.UP)
		sign.rotate_y(PI)
		add_child(sign)

func _build_aisles_and_distant_lights() -> void:
	var aisle_mat := StandardMaterial3D.new()
	aisle_mat.albedo_color = Color("0b0e14")
	aisle_mat.roughness = 0.95
	for aisle in range(20):
		var angle := TAU * float(aisle) / 20.0 + 0.025
		for tier in range(TIER_RADII.size()):
			var radius: float = TIER_RADII[tier]
			var y: float = TIER_HEIGHTS[tier] - 0.075
			var aisle_box := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.30 if tier < 2 else 0.37, 0.06, 1.35)
			aisle_box.mesh = box
			aisle_box.position = Vector3(cos(angle) * radius, y, sin(angle) * radius)
			aisle_box.rotation.y = -angle
			aisle_box.material_override = aisle_mat
			add_child(aisle_box)
			var marker_pos := Vector3(cos(angle) * (radius - 0.46), y + 0.046, sin(angle) * (radius - 0.46))
			var marker := _emissive_box("Low aisle step light", marker_pos, Vector3(0.045, 0.022, 0.18), Color("61748b"), 0.18)
			marker.rotation.y = -angle
			add_child(marker)
	for i in range(30):
		var angle := TAU * float(i) / 30.0
		var pos := Vector3(cos(angle) * 13.75, 4.0 + _rng.randf_range(-0.25, 0.3), sin(angle) * 13.75)
		var lamp := _emissive_box("Distant concourse glint", pos, Vector3(0.08, 0.035, 0.13), Color("a8b7c8"), 0.34)
		lamp.rotation.y = -angle
		add_child(lamp)
	# Sparse warm camera flashes appear as individual tiny glints in the upper decks.
	for i in range(24):
		var angle := _rng.randf_range(0.0, TAU)
		var radius := _rng.randf_range(8.7, 12.9)
		var pos := Vector3(cos(angle) * radius, _rng.randf_range(1.2, 4.05), sin(angle) * radius)
		var flash := _emissive_box("Distant camera flash", pos, Vector3(0.038, 0.028, 0.045), Color("efd9b7"), 0.42)
		flash.rotation.y = -angle
		add_child(flash)

func _capsule(radius: float, height: float, radial: int, rings: int) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = radial
	mesh.rings = rings
	return mesh

func _sphere(radius: float, height: float, radial: int, rings: int) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = radial
	mesh.rings = rings
	return mesh

func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

func _add_round_band(radius: float, y: float, width: float, color: Color) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius - width * 0.5
	torus.outer_radius = radius + width * 0.5
	torus.rings = 72
	torus.ring_segments = 8
	ring.mesh = torus
	ring.position.y = y
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	ring.material_override = mat
	add_child(ring)

func _emissive_box(label: String, pos: Vector3, size: Vector3, color: Color, energy: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.72
	node.material_override = mat
	return node




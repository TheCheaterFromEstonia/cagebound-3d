extends Node3D

const RING_SEGMENTS := 20

func build(red: bool, skin: StandardMaterial3D) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var face_material := skin.duplicate() as StandardMaterial3D
	var skull := MeshInstance3D.new()
	skull.name = "Sculpted skull and jaw"
	skull.mesh = _make_skull_mesh()
	skull.material_override = face_material
	add_child(skull)
	_build_ears(face_material)
	_build_face(face_material)
	_build_hair(red)
	_build_beard(red)

func _make_skull_mesh() -> ArrayMesh:
	# Elliptical horizontal rings form one continuous skull, cheeks, jaw and chin.
	# Angle advances clockwise when seen from above; triangle order faces outward.
	var profile := [
		[-0.135, 0.026, 0.052, -0.004],
		[-0.124, 0.043, 0.071, 0.000],
		[-0.102, 0.058, 0.083, 0.002],
		[-0.074, 0.070, 0.091, 0.002],
		[-0.038, 0.078, 0.098, 0.000],
		[0.006, 0.081, 0.103, 0.001],
		[0.052, 0.079, 0.101, 0.002],
		[0.085, 0.070, 0.091, 0.002],
		[0.105, 0.052, 0.073, 0.001],
		[0.113, 0.024, 0.040, 0.000]
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for row in profile:
		var ring := PackedVector3Array()
		for i in range(RING_SEGMENTS):
			var angle := TAU * float(i) / float(RING_SEGMENTS)
			var x := sin(angle) * float(row[1])
			var z := float(row[3]) - cos(angle) * float(row[2])
			ring.append(Vector3(x, float(row[0]), z))
		rings.append(ring)
	for row in range(rings.size() - 1):
		for i in range(RING_SEGMENTS):
			var next := (i + 1) % RING_SEGMENTS
			var lower_a := rings[row][i]
			var upper_a := rings[row + 1][i]
			var upper_b := rings[row + 1][next]
			var lower_b := rings[row][next]
			st.add_vertex(lower_a)
			st.add_vertex(upper_b)
			st.add_vertex(upper_a)
			st.add_vertex(lower_a)
			st.add_vertex(lower_b)
			st.add_vertex(upper_b)
	# Close the pointed chin and rounded crown with small face fans.
	var bottom_center := Vector3(0, -0.135, -0.004)
	for i in range(RING_SEGMENTS):
		var next := (i + 1) % RING_SEGMENTS
		st.add_vertex(bottom_center)
		st.add_vertex(rings[0][i])
		st.add_vertex(rings[0][next])
	var top_center := Vector3(0, 0.115, 0)
	var top_ring := rings[rings.size() - 1]
	for i in range(RING_SEGMENTS):
		var next := (i + 1) % RING_SEGMENTS
		st.add_vertex(top_center)
		st.add_vertex(top_ring[next])
		st.add_vertex(top_ring[i])
	st.generate_normals()
	return st.commit()

func _build_ears(face: StandardMaterial3D) -> void:
	var ear_mat := face.duplicate() as StandardMaterial3D
	for side in [-1.0, 1.0]:
		_add_ellipsoid("Attached ear", Vector3(side * 0.078, -0.023, -0.001), Vector3(0.012, 0.027, 0.017), ear_mat)
	var inner := _mat(Color("765a4c"), 0.85)
	_add_ellipsoid("Left ear fold", Vector3(-0.081, -0.020, -0.014), Vector3(0.004, 0.011, 0.003), inner)
	_add_ellipsoid("Right ear fold", Vector3(0.081, -0.020, -0.014), Vector3(0.004, 0.011, 0.003), inner)

func _build_face(face: StandardMaterial3D) -> void:
	# Nose bridge and tip sit into the cheek surface to keep one readable silhouette.
	_add_ellipsoid("Nose bridge", Vector3(0, -0.026, -0.098), Vector3(0.013, 0.028, 0.021), face)
	_add_ellipsoid("Nose tip", Vector3(0, -0.050, -0.105), Vector3(0.017, 0.012, 0.015), face)
	var crease := _mat(Color("4a3832"), 0.78)
	_add_ellipsoid("Left nostril shadow", Vector3(-0.009, -0.058, -0.119), Vector3(0.004, 0.0025, 0.002), crease)
	_add_ellipsoid("Right nostril shadow", Vector3(0.009, -0.058, -0.119), Vector3(0.004, 0.0025, 0.002), crease)

	var brow_mat := _mat(Color("302722"), 0.88)
	var eye_mat := _mat(Color("17191d"), 0.32)
	var iris_mat := _mat(Color("5a4434"), 0.28)
	for side in [-1.0, 1.0]:
		_add_ellipsoid("Eye socket", Vector3(side * 0.032, -0.016, -0.090), Vector3(0.012, 0.0065, 0.005), eye_mat)
		_add_ellipsoid("Iris", Vector3(side * 0.032, -0.016, -0.094), Vector3(0.0042, 0.0042, 0.0025), iris_mat)
		var brow := _add_ellipsoid("Brow ridge", Vector3(side * 0.032, 0.001, -0.088), Vector3(0.021, 0.0055, 0.007), brow_mat)
		brow.rotation.z = side * -0.10
	var lip_mat := _mat(Color("503934"), 0.82)
	_add_ellipsoid("Upper lip", Vector3(0, -0.066, -0.095), Vector3(0.021, 0.004, 0.006), lip_mat)
	_add_ellipsoid("Lower lip", Vector3(0, -0.075, -0.091), Vector3(0.018, 0.004, 0.005), face)

func _build_hair(red: bool) -> void:
	var hair_color := Color("1b1715") if red else Color("292726")
	var hair_mat := _mat(hair_color, 0.92)
	var center_y := 0.092 if red else 0.090
	var cap_y := 0.022 if red else 0.025
	var cap := _add_ellipsoid("Close cropped hair", Vector3(0, center_y, 0.001), Vector3(0.078, cap_y, 0.085), hair_mat)
	# A compact frontal hairline changes the close crop between the two corners.
	if red:
		_add_ellipsoid("Tight squared hairline", Vector3(0, 0.080, -0.060), Vector3(0.053, 0.008, 0.022), hair_mat)
	else:
		_add_ellipsoid("Soft cropped fringe", Vector3(0, 0.078, -0.064), Vector3(0.058, 0.011, 0.020), hair_mat)
	# Slight sideburns merge into the ear line and facial hair.
	for side in [-1.0, 1.0]:
		_add_ellipsoid("Sideburn", Vector3(side * 0.072, -0.027, -0.042), Vector3(0.008, 0.025, 0.019), hair_mat)

func _build_beard(red: bool) -> void:
	var beard_color := Color("211916") if red else Color("342722")
	var beard_mat := _mat(beard_color, 0.94)
	var mustache_mat := beard_mat.duplicate() as StandardMaterial3D
	if red:
		# Close full jaw stubble and a short moustache.
		_add_ellipsoid("Close jaw beard", Vector3(0, -0.093, -0.074), Vector3(0.066, 0.039, 0.023), beard_mat)
		_add_ellipsoid("Moustache", Vector3(0, -0.059, -0.099), Vector3(0.025, 0.010, 0.009), mustache_mat)
	else:
		# Tighter moustache with a compact chin beard gives the blue corner a distinct profile.
		_add_ellipsoid("Chin beard", Vector3(0, -0.102, -0.076), Vector3(0.036, 0.031, 0.023), beard_mat)
		_add_ellipsoid("Short moustache", Vector3(0, -0.058, -0.098), Vector3(0.022, 0.008, 0.008), mustache_mat)

func _add_ellipsoid(label: String, position: Vector3, dimensions: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 12
	mesh.rings = 7
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = mesh
	item.position = position
	item.scale = dimensions
	item.material_override = material
	add_child(item)
	return item

func _mat(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = 0.0
	return material


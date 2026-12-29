extends Skeleton3D
# Bind the joined meshes to the existing solver transforms in fighter space.
# The additional cloth drivers allow femur rotation without twisting the waistband.
const NAMES = ["hips","spine","shorts.L","shorts.R","thigh.L","calf.L","thigh.R","calf.R"]
const ORIGINS = [
	Vector3.ZERO,Vector3(0,.045,0),Vector3(-.098,0,0),Vector3(.098,0,0),
	Vector3(-.098,0,0),Vector3(-.098,-.442,0),Vector3(.098,0,0),Vector3(.098,-.442,0)
]

var shorts_material: StandardMaterial3D

func build(data,skin_material,cloth_material):
	var binding = Skin.new()
	for i in NAMES.size():
		add_bone(NAMES[i])
		set_bone_rest(i,Transform3D(Basis.IDENTITY,ORIGINS[i]))
		binding.add_bind(i,Transform3D(Basis.IDENTITY,-ORIGINS[i]))
	for id in ["shorts","legs"]:
		var src = data[id]
		var arrays = []
		arrays.resize(Mesh.ARRAY_MAX)
		var points = PackedVector3Array()
		var normals = PackedVector3Array()
		var colors = PackedColorArray()
		for j in range(0,src.v.size(),3):
			points.append(Vector3(src.v[j],src.v[j+1],src.v[j+2]))
			normals.append(Vector3(src.n[j],src.n[j+1],src.n[j+2]))
		var part = MeshInstance3D.new()
		part.name = id
		part.skin = binding
		part.skeleton = NodePath("..")
		if id=="shorts":
			var cloth = cloth_material.duplicate()
			shorts_material=cloth
			cloth.vertex_color_use_as_albedo = true
			cloth.vertex_color_is_srgb = true
			cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
			for mix_value in src.trim:
				colors.append(Color.WHITE.lerp(Color("737580"),mix_value))
			arrays[Mesh.ARRAY_COLOR] = colors
			part.material_override = cloth
		else:
			part.material_override = skin_material
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(src.i)
		arrays[Mesh.ARRAY_BONES] = PackedInt32Array(src.bones)
		arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(src.weights)
		var geometry = ArrayMesh.new()
		geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		part.mesh = geometry
		add_child(part)

func follow(body):
	set_bone_pose(0,body.hips.transform)
	set_bone_pose(1,body.chest.transform)
	for i in 2:
		var thigh = body.legs[i][0]
		var pelvis = body.hips.basis
		var swing = Quaternion(-pelvis.y,thigh.basis.y.normalized())
		set_bone_pose(2+i,Transform3D(Basis(swing)*pelvis,thigh.position))
		for j in 2:
			var segment = body.legs[i][j]
			# The solver points +Y down each segment. Skin rest is upright.
			var b = segment.basis
			set_bone_pose(4+i*2+j,Transform3D(Basis(b.x,-b.y,-b.z),segment.position))

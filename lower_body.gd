extends Skeleton3D
# Bind the Blender mesh directly to the live thigh, shin and foot transforms.
# The separate cloth drivers let the hem swing without twisting the waistband.
const NAMES = ["hips","spine","shorts.L","shorts.R","thigh.L","calf.L","thigh.R","calf.R","foot.L","foot.R"]
const ORIGINS = [
	Vector3.ZERO,Vector3(0,.045,0),Vector3(-.098,0,0),Vector3(.098,0,0),
	Vector3(-.098,0,0),Vector3(-.098,-.442,0),Vector3(.098,0,0),Vector3(.098,-.442,0),
	Vector3(-.098,-.852,0),Vector3(.098,-.852,0)
]

class Kit extends ShaderMaterial:
	var albedo_color:Color:
		set(value):
			albedo_color=value
			set_shader_parameter("kit",value)

var shorts_material: Kit

static func load_legs() -> Dictionary:
	var state := GLTFState.new()
	if GLTFDocument.new().append_from_file("res://legs.glb",state)!=OK:
		return {}
	if state.meshes.size()!=1 or state.skins.size()!=1:
		return {}
	# Vertex JOINTS_0 entries index the glTF skin, not the runtime bone list.
	# In this flat solver all bind axes are identity in fighter space.
	var binding := Skin.new()
	var seen := []
	for joint in state.json.skins[0].joints:
		var index := NAMES.find(state.json.nodes[int(joint)].name)
		if index<4 or index in seen:
			return {}
		seen.append(index)
		binding.add_bind(index,Transform3D(Basis.IDENTITY,-ORIGINS[index]))
	if seen.size()!=6:
		return {}
	return {"mesh":state.meshes[0].mesh.get_mesh(),"binding":binding}

func build(data,skin_material,cloth_material,sponsor=0):
	var clothing := Skin.new()
	for i in NAMES.size():
		add_bone(NAMES[i])
		set_bone_rest(i,Transform3D(Basis.IDENTITY,ORIGINS[i]))
		if i<4:
			clothing.add_bind(i,Transform3D(Basis.IDENTITY,-ORIGINS[i]))

	var src = data.shorts
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	var points = PackedVector3Array()
	var normals = PackedVector3Array()
	var uv = PackedVector2Array()
	for j in range(0,src.v.size(),3):
		points.append(Vector3(src.v[j],src.v[j+1],src.v[j+2]))
		normals.append(Vector3(src.n[j],src.n[j+1],src.n[j+2]))
	for v in points: uv.append(Vector2(v.x,v.y))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(src.i)
	arrays[Mesh.ARRAY_BONES] = PackedInt32Array(src.bones)
	arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(src.weights)
	var geometry = ArrayMesh.new()
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	shorts_material=Kit.new()
	shorts_material.shader=preload("res://kit.gdshader")
	shorts_material.albedo_color=cloth_material.albedo_color
	shorts_material.set_shader_parameter("sponsor",sponsor)
	var material = skin_material.duplicate()
	material.vertex_color_use_as_albedo = true
	var nails = material.duplicate()
	nails.albedo_color = material.albedo_color.lightened(.14)
	nails.roughness = .54
	_attach("legs",data.legs.mesh,data.legs.binding,material,nails)
	# Keep a single-material mesh last. In Godot 4.8 headless, freeing a
	# multi-surface override first produces null material errors on teardown.
	_attach("shorts",geometry,clothing,shorts_material)

func _attach(id,geometry,binding,material,nails=null):
	var part := MeshInstance3D.new()
	part.name = id
	part.skin = binding
	part.skeleton = NodePath("..")
	part.mesh = geometry
	if nails:
		for i in geometry.get_surface_count():
			var is_nail = geometry.surface_get_material(i).resource_name=="Nails"
			part.set_surface_override_material(i,nails if is_nail else material)
	else:
		part.material_override = material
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
			var b = segment.basis
			set_bone_pose(4+i*2+j,Transform3D(Basis(b.x,-b.y,-b.z),segment.position))
		# Foot node points +Y along the toes, Blender skin points -Z.
		var foot = body.legs[i][2]
		var axes = foot.basis
		set_bone_pose(8+i,Transform3D(Basis(axes.x,axes.z,-axes.y),foot.position))

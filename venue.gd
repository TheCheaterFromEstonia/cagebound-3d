extends Node3D
const R := 4.55
const H := 1.62
const BLACK := Color("14151a")
const WHITE := Color("ededec")
const RED := Color("cd172f")
var crowd = preload("res://crowd.gd").new()
var panels := []
var pads := []
var font := SystemFont.new()

var level=0
const HALLS=["harbor_hall","northstar_pavilion","apex_dome"]
const MARK=["HFL","NC","APEX"]
const BRAND=["HARBOR FIGHT LEAGUE","NORTHSTAR COMBAT","APEX CHAMPIONSHIP"]
const AD=[["Pier 9 Bikes","Quay Coffee"],["Polar Run","Frostline","Jetwave","Orbit Fit"],["RINGFUEL","VOLTSHIFT","STORM LAB","AXIOM"]]

func hall():
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	if doc.append_from_file("res://"+HALLS[level]+".glb",state)!=OK or state.meshes.size()!=1:
		push_error("Venue mesh unavailable")
		return
	var model=doc.generate_scene(state)
	model.name="Architecture"
	add_child(model)

func _ready():
	font.font_names = PackedStringArray(["Impact","Bahnschrift","sans-serif"])
	var world = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("05060a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(["efcfac","a5c5fc","bcc8db"][level])
	env.ambient_light_energy = [.48,.36,.29][level]
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = env
	add_child(world)
	hall()
	var mat=preload("res://canvas_mat.gd").new()
	mat.level=level
	mat.sponsors=AD[level]
	mat.brand=BRAND[level]
	add_child(mat)
	crowd.level=level
	add_child(crowd)
	var deck = cylinder(self,Vector3(0,-.38,0),4.73,.72,BLACK)
	deck.mesh.radial_segments = 8
	deck.rotation.y = PI/8
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 8:
		side(i)
	spot(Vector3(-3.2,7,3.8),Color("fff1e0"),2.55,true)
	spot(Vector3(4,6,2),Color("d4e4ff"),1.47,false)
	spot(Vector3(0,6,-4),Color("dbeaff"),3.8,true)

func spot(pos,tint,power,shadows):
	var lamp = SpotLight3D.new()
	add_child(lamp)
	lamp.position = pos
	lamp.look_at(Vector3.UP*.3)
	lamp.light_color = tint
	lamp.spot_range = 14
	lamp.spot_angle = 47
	lamp.spot_angle_attenuation = .45
	lamp.light_energy = power*.45
	lamp.shadow_enabled = shadows
	lamp.shadow_normal_bias = 1.1
	lamp.shadow_bias = .043
	lamp.shadow_blur = 1.55

func cylinder(parent,pos,r,h,color):
	var n = MeshInstance3D.new()
	var m = CylinderMesh.new()
	m.radial_segments = 24
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = .66
	n.mesh = m
	n.material_override = mat
	parent.add_child(n)
	n.position = pos
	return n

func lettering(parent,pos,words,height,tint,vertical=false):
	var label = Label3D.new()
	label.font = font
	label.font_size = 82
	label.outline_size = 0
	label.modulate = tint
	label.pixel_size = height / 82
	label.text = words
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(label)
	label.position = pos
	if vertical:
		label.rotation.z = PI/2

func side(i):
	var a = Vector3.RIGHT.rotated(Vector3.UP,PI/8+i*PI/4)*R
	var b = a.rotated(Vector3.UP,PI/4)
	var mid = (a+b)*.5
	var length = a.distance_to(b)
	var wall = Node3D.new()
	add_child(wall)
	wall.position=mid
	wall.look_at(mid*2)
	panels.append(wall)
	var fence = MeshInstance3D.new()
	fence.mesh = QuadMesh.new()
	fence.mesh.size = Vector2(length,H)
	var material = ShaderMaterial.new()
	material.shader = preload("res://chain.gdshader")
	fence.material_override = material
	fence.position.y=H*.5
	fence.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.add_child(fence)
	for y in [.055,H]:
		var rail = cylinder(wall,Vector3.UP*y,.059,length,BLACK)
		rail.rotation.z = PI/2
		for x in [-1.03,1.03]:
			var seam = cylinder(wall,Vector3(x,y,0),.061,.026,Color("303037"))
			seam.rotation.z = PI/2
	lettering(wall,Vector3(0,H,.061),BRAND[level] if i%2==0 or level==0 else AD[level][i/2],.092,WHITE)
	for x in [-1.27,1.27]:
		lettering(wall,Vector3(x,H,.061),MARK[level],.09,Color(["efa549","54cafe","fe3055"][level]))
	var corner = Node3D.new()
	add_child(corner)
	pads.append(corner)
	corner.position=a*.984
	corner.look_at(a*2)
	var color = WHITE if a.x < -2.8 else (RED if a.x>2.8 else BLACK)
	cylinder(corner,Vector3(0,.84,-.068),.068,1.69,BLACK)
	cylinder(corner,Vector3(0,.81,.032),.119,1.53,color)
	for y in [.09,1.53]:
		cylinder(corner,Vector3(0,y,.032),.121,.023,Color("313138"))
	lettering(corner,Vector3(0,.81,.154),MARK[level] if i%2==0 or (level==0 and i%4==3) else AD[level][(i/2)%AD[level].size()],.144,BLACK if color==WHITE else WHITE,true)

func track(camera_pos):
	for panel in panels:
		panel.visible = panel.position.normalized().dot(camera_pos)<4.03
	for pad in pads:
		pad.visible = pad.position.normalized().dot(camera_pos)<4.06

extends Node3D
# Segmented Blender mesh in metres, local forward -Z. Joint origins are in fighter space.
static var shapes := {}
var chest := Node3D.new()
var torso: MeshInstance3D
# The upper chest follows the same local displacement as each socket.
const SOCKET=[Vector3(-.194,.488,0),Vector3(.194,.488,0)]
const CLAVICLE=[Vector3(.020,.097,-.036),Vector3(-.020,.103,-.036)]

var hips := Node3D.new()
var lower = preload("res://lower_body.gd").new()
var head := MeshInstance3D.new()
var head_spring := Vector3.ZERO
var head_speed := Vector3.ZERO
var injuries := Vector2.ZERO
var facial_skin: ShaderMaterial

func clear_face():
	flinch_time=0.
	injuries=Vector2.ZERO
	if facial_skin:
		facial_skin.set_shader_parameter("injury",injuries)

func mark_face(local_x,damage):
	flinch_time=.135
	var side=0 if local_x<0 else 1
	injuries[side]=minf(1,injuries[side]+damage/34.0)
	if facial_skin:
		facial_skin.set_shader_parameter("injury",injuries)
var cancel := 1.0
var cancelled := false
var cancel_u := 0.0
var last_u := 0.0
var shell := 0.0
const Footwork=preload("res://footwork.gd")
var gait=Footwork.new()
var swing_leg: int:
	get: return gait.swing
const BALL=Vector3(0,.178,-.044)
var kick_anchor:=Vector3.ZERO
var kick_anchor_set:=false
const BASE_FEET=Footwork.BASE
const TOE_YAW=Footwork.YAW
var _pose_state_initialized := false
var _pose_attack_state := -2
var _pose_guard_state := false
var _blend_plants := false
var _pose_low_guard_state := false
var _pose_interrupt_state := false
var _pose_transition_elapsed := 1.0
var _pose_transition_duration := 0.08
var _pose_transition_from: Array[Transform3D] = []

var last_pose: Array[Transform3D]=[]
var pose_dt=0.
var outgoing: Array[Transform3D]=[]
var velocity_pose: Array[Transform3D]=[]
var link_duration=0.
var link_clock=0.
var link_carry=0.
var sample_dt=0.

var reload_z=0.

func begin_link(edge,extent):
	reload_z=minf(extent,arms[0][2].position.z)+.14
	outgoing=_capture_pose()
	velocity_pose=last_pose
	sample_dt=pose_dt
	link_duration=edge[1]
	link_carry=edge[2]
	link_clock=0.
	_pose_transition_from.clear()

func blend_link(dt):
	link_clock+=dt
	var t=minf(1,link_clock/link_duration)
	# Extrapolate the last two solved poses, fading the velocity before
	# it can overextend the arm. Re-solve both hinges after interpolation.
	var predicted: Array[Transform3D]=outgoing.duplicate()
	if sample_dt>0 and velocity_pose.size()==outgoing.size():
		var horizon=link_clock*pow(1.-t,2)/sample_dt
		for i in outgoing.size():
			var cur=outgoing[i]
			var old=velocity_pose[i]
			predicted[i].origin+=((cur.origin-old.origin)*horizon).limit_length(.08)
			var dq=cur.basis.orthonormalized().get_rotation_quaternion()*old.basis.orthonormalized().get_rotation_quaternion().inverse()
			if dq.w<0: dq=-dq
			if dq.w<.999999:
				predicted[i].basis=Basis(dq.get_axis().normalized(),minf(.32,dq.get_angle()*horizon))*cur.basis
	_blend_pose(predicted,smoothstep(0,1,t))
	if t>=1: outgoing.clear()

func reset_motion():
	outgoing.clear()
	last_pose=[]
	pose_dt=0.
	transform=Transform3D.IDENTITY
	_pose_state_initialized=false
	_pose_transition_from.clear()
	_pose_transition_elapsed=1.0
	gait.reset()
	kick_anchor_set=false
	head_speed=Vector3.ZERO
	head_spring=Vector3.ZERO
	cancelled=false
	cancel=1.0
	shell=0

func cancel_strike():
	cancelled=true
	cancel_u=last_u

func impact(direction,power):
	head_speed+=(Vector3(14*direction.z,-16*direction.x,-6*direction.x)*power).limit_length(19)

var legs := []
var arms := []
var cover := 0.0
var kick_pos := Vector3.ZERO
var hand_pos := Vector3.ZERO
var recoil := Vector2.ZERO
var velocity := Vector2.ZERO
var target_distance := 1.4
var striking_point := Vector3.ZERO
var max_error := 0.0

func _shoulder(i):
	return chest.transform*(SOCKET[i]+CLAVICLE[i]*torso.get_blend_shape_value(i))

static func _shoulder_weight(p,side):
	return smoothstep(.015,.194,side*p.x)*smoothstep(.275,.488,p.y)

static func _shoulder_shape(arrays,index):
	var side=index*2-1
	var shift=CLAVICLE[index]
	var vertices=PackedVector3Array()
	var normal=PackedVector3Array()
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		var p=arrays[Mesh.ARRAY_VERTEX][i]
		var n=arrays[Mesh.ARRAY_NORMAL][i]
		var w=_shoulder_weight(p,side)
		vertices.append(p+shift*w)
		# Transform normals by the inverse transpose of the local stretch.
		var dx=(_shoulder_weight(p+Vector3.RIGHT*.001,side)-w)*1000.
		var dy=(_shoulder_weight(p+Vector3.UP*.001,side)-w)*1000.
		var grad=Vector3(dx,dy,0.)
		normal.append((n-grad*(shift.dot(n)/(1.+grad.dot(shift)))).normalized())
	var shape=[]
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX]=vertices
	shape[Mesh.ARRAY_NORMAL]=normal
	return shape

func paint(col,rough=.7):
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(col)
	m.roughness=rough
	return m

# Blender-authored additive motion on the existing Striker skeleton. Only the
# hip and spine tracks are sampled. Wrists and ankles remain live IK targets.
static var transfer: Animation
static var hip_track := -1
static var spine_track := -1

func load_transfer():
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	if doc.append_from_file("res://strike_transfer.glb",state)!=OK:
		return false
	var rig=doc.generate_scene(state,60)
	if not rig: return false
	var player=rig.get_node_or_null("AnimationPlayer")
	if player and player.has_animation("StrikeTransfer"):
		transfer=player.get_animation("StrikeTransfer")
		hip_track=transfer.find_track("Striker/Skeleton3D:hips",Animation.TYPE_POSITION_3D)
		spine_track=transfer.find_track("Striker/Skeleton3D:spine",Animation.TYPE_ROTATION_3D)
	rig.free()
	return hip_track>=0 and spine_track>=0

func load_shapes():
	if not load_transfer():
		push_error("Missing Striker transfer tracks")
		return false
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	var err=doc.append_from_file("res://mma_glove.glb",state)
	if err!=OK or state.meshes.is_empty():
		push_error("Cannot load mma_glove.glb")
		return false
	var loaded = {"mma_glove":state.meshes[0].mesh.get_mesh()}
	var face=GLTFState.new()
	var result=doc.append_from_file("res://fighter_fade.glb",face)
	if result!=OK or face.meshes.is_empty():
		push_error("Cannot load fighter_fade.glb")
		return false
	loaded["hair_base"]=face.meshes[0].mesh.get_mesh()
	var portrait=GLTFState.new()
	if doc.append_from_file("res://portrait.glb",portrait)!=OK or portrait.meshes.size()!=1:
		push_error("Cannot load portrait.glb")
		return false
	loaded["head"]=portrait.meshes[0].mesh.get_mesh()
	var catalog=GLTFState.new()
	if GLTFDocument.new().append_from_file("res://haircuts.glb",catalog)!=OK: return false
	for i in catalog.meshes.size():
		loaded[catalog.json.meshes[i].name]=catalog.meshes[i].mesh.get_mesh()
	for i in range(6,preload("res://career_content.gd").HAIR.size()):
		if not loaded.has("Cut%02d"%i): return false
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://striker.json"))
	var parts = ["arm","forearm","tape","torso"]
	if not data is Dictionary or not data.has_all(parts):
		push_error("Missing or incomplete striker.json")
		return false
	var garment = JSON.parse_string(FileAccess.get_file_as_string("res://lower_body.json"))
	if not garment is Dictionary or not garment.has("shorts"):
		push_error("Missing lower_body.json. Rebuild with node tools/lower_body.mjs.")
		return false
	garment["legs"]=preload("res://lower_body.gd").load_legs()
	if garment.legs.is_empty():
		push_error("Missing or incomplete legs.glb")
		return false
	loaded["lower"]=garment
	var athlete=GLTFState.new()
	if doc.append_from_file("res://athlete.glb",athlete)!=OK:
		push_error("Missing athlete.glb")
		return false
	# Keep the procedural IK and shoulder morphs. Use Blender's local
	# segment coordinates, without the preview armature's rest transforms.
	var sculpt={}
	for i in athlete.meshes.size():
		var key=athlete.json.meshes[i].name.trim_prefix("Athlete_")
		sculpt[key]=athlete.meshes[i].mesh.get_mesh().surface_get_arrays(0)
	if not sculpt.has_all(["arm","forearm","torso"]):
		push_error("Incomplete athlete.glb")
		return false
	for id in parts:
		var s = data[id]
		var arrays = []
		arrays.resize(Mesh.ARRAY_MAX)
		for pair in [[Mesh.ARRAY_VERTEX,s.v],[Mesh.ARRAY_NORMAL,s.n]]:
			var pts=PackedVector3Array()
			var source = sculpt[id][pair[0]] if sculpt.has(id) else pair[1]
			for p in source:
				var point=Vector3(p[0],p[1],p[2])
				if id=="torso" and pair[0]==Mesh.ARRAY_VERTEX:
					# Keep the hidden abdominal ring inside the waistband during lean.
					var width=lerpf(.78,1.0,smoothstep(0,.075,point.y))
					point.x*=width
					point.z*=width
					var taper=smoothstep(.55,.68,point.y)
					point.z-=.046*taper
					point.y-=.036*taper
					point.x*=1-.15*taper
				pts.append(point)
			arrays[pair[0]]=pts
		arrays[Mesh.ARRAY_INDEX]=sculpt[id][Mesh.ARRAY_INDEX] if sculpt.has(id) else PackedInt32Array(s.i)
		var mesh = ArrayMesh.new()
		if id=="torso":
			arrays[Mesh.ARRAY_COLOR]=sculpt[id][Mesh.ARRAY_COLOR]
			mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
			mesh.add_blend_shape("LeadShoulder")
			mesh.add_blend_shape("RearShoulder")
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,
				[_shoulder_shape(arrays,0),_shoulder_shape(arrays,1)])
		else:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		loaded[id]=mesh
	shapes=loaded
	return true

func piece(parent,id,mat):
	var part = MeshInstance3D.new()
	part.name=id
	part.mesh=shapes[id]
	part.material_override=mat
	parent.add_child(part)
	return part

var profile={}

# Only the legacy hair surfaces are needed. The face is a shared rigid mesh.
func attach_hair(color,skin):
	var source=shapes["hair_base"]
	var style=profile.get("hair",1)
	if style==0: return
	var result=ArrayMesh.new()
	for i in source.get_surface_count():
		var mat=source.surface_get_material(i)
		var group=mat.resource_name.get_slice(".",0)
		if group not in ["Crop","Roots","Umber","Tips","Fade"]: continue
		if style>=5 and group!="Fade": continue
		var arrays=source.surface_get_arrays(i)
		if group=="Fade":
			var points=arrays[Mesh.ARRAY_VERTEX]
			for k in points.size():
				if points[k].z>.06: points[k].z+=.001
			arrays[Mesh.ARRAY_VERTEX]=points
		if style in [2,4]:
			var vertices=arrays[Mesh.ARRAY_VERTEX]
			for k in vertices.size():
				var v=vertices[k]
				var crown=smoothstep(.062,.12,v.y)
				var wave=sin(v.x*215.)*cos(v.z*194.)
				v.y+=crown*(.024+.003*wave if style==4 else -.006)
				vertices[k]=v
			arrays[Mesh.ARRAY_VERTEX]=vertices
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var dye=paint("211916",1.)
		dye.metallic_specular=0.
		dye.cull_mode=BaseMaterial3D.CULL_DISABLED
		dye.albedo_color=color.lerp(skin.albedo_color,.38) if group=="Fade" else color
		result.surface_set_material(result.get_surface_count()-1,dye)
	var cap=MeshInstance3D.new()
	cap.mesh=result
	head.add_child(cap)

var blink_clock=0.
var blink_interval=4.
var flinch_time=0.

func expression(dt,down):
	if not facial_skin: return
	blink_clock=fmod(blink_clock+dt,blink_interval)
	flinch_time=maxf(0.,flinch_time-dt)
	var closed=smoothstep(.0,.068,blink_clock)*(1.-smoothstep(.075,.178,blink_clock))
	facial_skin.set_shader_parameter("blink",1. if down else maxf(closed,smoothstep(.0,.11,flinch_time)))

func hair_color():
	var natural=["38251c","211916","994426","c49a5e","191316","49362a"]
	if profile.get("dye",0)>0: return Color(preload("res://career_content.gd").DYES[profile.dye])
	return Color(natural[profile.hair] if profile.hair<6 else "36241d")

func build(red):
	if shapes.is_empty() and not load_shapes():
		return false
	var tone="955638" if red else "c58765"
	if profile: tone=preload("res://career_content.gd").SKIN[profile.skin]
	var skin=paint(tone,.62)
	
	var shorts = paint("531823" if red else "132841")
	var tape = paint("d51427" if red else "1474de")
	add_child(chest)
	add_child(hips)
	add_child(head)
	head.mesh=shapes["head"]
	head.scale=Vector3(1.045,1.,1.02)
	var color=hair_color() if profile else Color("30221c" if red else "422e24")
	var identity=absi(hash(profile.get("name","Red" if red else "Blue")))
	var shape=Vector3(identity%19,(identity/19)%19,(identity/361)%19)/9.-Vector3.ONE
	blink_clock=.5+float(identity%27)*.1
	blink_interval=3.55+float(identity%21)*.08
	facial_skin=ShaderMaterial.new()
	facial_skin.shader=preload("res://facial_damage.gdshader")
	facial_skin.set_shader_parameter("tone",skin.albedo_color)
	facial_skin.set_shader_parameter("shape",shape)
	facial_skin.set_shader_parameter("hair",color)
	facial_skin.set_shader_parameter("beard",[0.,.42,.94][profile.get("beard",2)])
	head.material_override=facial_skin
	attach_hair(color,skin)
	if profile and profile.hair>=6:
		var cut=piece(head,"Cut%02d"%profile.hair,paint("221815"))
		cut.material_override.albedo_color=hair_color()
		cut.material_override.roughness=1.
		cut.material_override.metallic_specular=0.
	var trunk_skin=skin.duplicate()
	trunk_skin.vertex_color_use_as_albedo=true
	torso=piece(chest,"torso",trunk_skin)
	for i in 2:
		var arm = piece(self,"arm",skin)
		var forearm = piece(self,"forearm",skin)
		piece(forearm,"tape",tape)
		var hand = Node3D.new()
		add_child(hand)
		var mitt = MeshInstance3D.new()
		mitt.mesh=shapes["mma_glove"]
		hand.add_child(mitt)
		if i==0:
			mitt.scale.x=-1
		for surface in mitt.mesh.get_surface_count():
			var name_id=mitt.mesh.surface_get_material(surface).resource_name.get_slice(".",0)
			var mats={"Skin":skin,"Leather":paint("15151a",.43),"Welt":paint("25262b"),"Stitch":paint("9a948e"),"Bone":paint("eeeae2")}
			mitt.set_surface_override_material(surface,mats.get(name_id,paint("15151a")))
		arms.append([arm,forearm,hand])
		var thigh = Node3D.new()
		var calf = Node3D.new()
		add_child(thigh)
		add_child(calf)
		var foot = Node3D.new()
		add_child(foot)
		legs.append([thigh,calf,foot])
	add_child(lower)
	lower.build(shapes["lower"],skin,shorts,profile.get("sponsor",int(red)))
	return true

# Solve the hinge in the plane selected by its pole. A small bend avoids lockout.
func solve(nodes,a,goal,pole,l1,l2,is_leg=false):
	var axis = (goal-a).normalized()
	# Limit flexion to 145 degrees and retain a little bend at full extension.
	var minimum=sqrt(l1*l1+l2*l2+2*l1*l2*cos(deg_to_rad(145.0)))
	var d = clampf(a.distance_to(goal),minimum,l1+l2-.002)
	var along = (l1*l1-l2*l2+d*d)/(2*d)
	var bend = pole.slide(axis)
	if bend.length_squared()<.0001:
		bend=nodes[0].basis.x.cross(axis)*(1 if is_leg else -1)
	bend=bend.normalized()
	# Local +Y runs down each segment. Use the shared hinge for roll. A
	# shortest arc from UP spins around the shin when it passes through DOWN.
	var hinge=axis.cross(bend).normalized()*(1 if is_leg else -1)
	var joint = a+axis*along+bend*sqrt(maxf(0,l1*l1-along*along))
	var end = a+axis*d
	var upper=(joint-a).normalized()
	var distal=(end-joint).normalized()
	nodes[0].position=a
	nodes[0].basis=Basis(hinge,upper,hinge.cross(upper))
	nodes[1].position=joint
	nodes[1].basis=Basis(hinge,distal,hinge.cross(distal))
	nodes[2].position=end
	max_error=maxf(max_error,maxf(absf(joint.distance_to(a)-l1),absf(joint.distance_to(end)-l2)))
	return end

func animate(f,dt,_speed):
	if f.interrupt or f.link_from<0 or dt<=0:
		outgoing.clear()
	if dt>0 and f.attack in [0,1,2,3]: last_pose=_capture_pose()
	pose_dt=dt
	if dt<=0:
		# Teleports and explicit pose samples must not inherit a previous blend.
		_pose_transition_from.clear()
		_pose_transition_elapsed=1.0
	elif outgoing.is_empty() and _pose_state_initialized and (
			f.attack != _pose_attack_state or f.interrupt != _pose_interrupt_state or
			(f.attack<4 and (f.guard != _pose_guard_state or f.low_guard != _pose_low_guard_state))):
		# Kick recovery already ramps the hands via cover. Restarting a
		# full-body blend there would also pull the supporting leg off line.
		_blend_plants=_pose_attack_state<4
		_pose_transition_from = _capture_pose()
		_pose_transition_elapsed = 0.0
		if f.interrupt and not _pose_interrupt_state:
			_pose_transition_duration = 0.065
		elif _pose_attack_state >= 0 and f.attack < 0:
			_pose_transition_duration = 0.095
		elif f.attack >= 0:
			_pose_transition_duration = 0.065
		else:
			_pose_transition_duration = 0.085
	var stance=gait.step(f,dt)
	cover=move_toward(cover,1 if f.guard else 0,dt*11)
	shell=move_toward(shell,1 if f.low_guard else 0,dt*10)
	velocity+=(-160*recoil-19*velocity)*dt
	recoil+=velocity*dt
	# Keep spring damping consistent across simulation rates.
	var substeps=clampi(ceili(dt*180.),1,12)
	var h=dt/substeps
	for j in substeps:
		head_speed+=(-465*head_spring-29*head_speed)*h
		head_spring+=head_speed*h
	head_spring=head_spring.limit_length(.48)
	var id=f.attack
	var u=f.elapsed/f.MOVES[id][3] if id>=0 else 0.0
	var high=id==f.HEAD_KICK
	var missed_high=high and not f.landed and not f.interrupt and u>f.ACTIVE_END
	if id>=0 and not high and f.stopped_at>=0:
		var back_time=f.elapsed-f.stopped_at
		# Keep the shoulder loaded longer than the hand on straight punches.
		var recoil_duration=[.257,.332,.305,.345,.34,.34][id]
		u=f.stopped_at/f.MOVES[id][3]*(1.0-smoothstep(0,recoil_duration,back_time))
	# Keep some shoulder load until the last legal handoff. The hand can
	# retract independently, then settle fully if no follow-up was queued.
	if id in [0,1,2,3] and not f.interrupt:
		var handoff=f.release_time()
		var finish=f.MOVES[id][1]
		if f.stopped_at>=0:
			var start_phase=f.stopped_at/f.MOVES[id][3]
			var loaded=minf(start_phase,.59)
			u=maxf(u,loaded*(1.-smoothstep(handoff-.025,finish,f.elapsed)))
		elif u>1.0:
			var progress=(f.elapsed-f.MOVES[id][3])/(finish-f.MOVES[id][3])
			u=1.+1.06*pow(clampf(progress,0.,1.),1.55)
	# Rewind from the actual contact angle, including early guard interceptions.
	if high and f.kick_contact_time>=0:
		var recoil_time=clampf((f.elapsed-f.kick_contact_time)/.42,0,1)
		u=f.kick_contact_time/f.MOVES[id][3]*pow(1.0-recoil_time,1.3)
	if not f.interrupt:
		cancelled=false
		cancel=1.0
	if cancelled:
		u=cancel_u
		cancel=move_toward(cancel,0,dt*6.2)
	last_u=u
	var drive=smoothstep(.08,.95,u)*(1-smoothstep(1.03,1.96,u))*cancel
	var snap=smoothstep(.34,1,u)*(1-smoothstep(1.04,1.76,u))*cancel
	var chamber=smoothstep(.08,.64,u)*(1-smoothstep(1.27,2.13,u))*cancel
	var load_up=smoothstep(0,.27,u)*(1-smoothstep(.27,.75,u))*cancel
	var leg=id>=4
	var rear=high or id%2==1
	var hook=id in [2,3]
	var side=1 if rear else -1
	var breathing=sin(f.breath)
	var stagger=smoothstep(0,.14,f.rock_duration-f.rocked)*smoothstep(0,.52,f.rocked)
	var rock_sway=stagger*sin(f.rocked*6.2)
	var sway=gait.weight+rock_sway
	var carry=0.
	var repeat=f.link_from==0 and id==0
	if f.link_from>=0 and not cancelled:
		carry=1.-smoothstep(.15,1.12,f.elapsed/f.MOVES[id][3])
		if repeat:
			drive=maxf(drive,.43*carry)
		else:
			drive=maxf(drive,.29*carry)
	var yaw=-.32+.068*gait.weight+side*(drive*(1.63 if id>=5 else (.47 if not rear else .97))-load_up*.20)
	var level=drive if f.low and not leg else 0.0
	var center=gait.support_shift+Vector3(.018*rock_sway,.819+.005*breathing-.013*absf(sway)-level*.110,.002)
	center.z-=drive*(.172 if hook else .14)
	# Transfer weight onto the planted lead foot at the edge of jab range.
	var head_jab=id==0 and not f.low
	var head_cross=id==1 and not f.low
	var straight=head_jab or head_cross
	var pocket=1.-smoothstep(1.09,1.32,target_distance) if head_cross else 0.
	# Pivot the rear foot and pelvis first. Let the shoulder finish the
	# turn as the arm straightens. Use the contact phase on the way back.
	var hip_lead=0.
	var shoulder_finish=0.
	if id==1:
		var room=1.-.42*pocket
		hip_lead=smoothstep(.08,.64,u)*(1.-smoothstep(1.02,1.90,u))*cancel*room
		shoulder_finish=smoothstep(.32,.86,u)*(1.-smoothstep(1.09,1.92,u))*cancel*room
		yaw+=.14*hip_lead
		center.x-=.009*hip_lead
		# Carry the rear shoulder forward as it rotates across the target.
		center.z-=.012*shoulder_finish
	var long_jab=smoothstep(1.19,1.36,target_distance) if head_jab else 0.
	var roll=smoothstep(.22,.85,u)*(1.-smoothstep(1.08,1.79,u))*cancel if head_jab else 0.
	if repeat and head_jab: roll=maxf(roll,.56*carry)
	if head_cross:
		# The rear hand has farther to travel. Start turning the shoulder
		# before the elbow opens and keep it up through the follow-through.
		roll=smoothstep(.15,.76,u)*(1.-smoothstep(1.09,1.82,u))*cancel
	torso.set_blend_shape_value(0,roll if head_jab else 0.)
	torso.set_blend_shape_value(1,roll if head_cross else 0.)
	# Keep weight over the lead leg through the short double-jab reload.
	var transfer_weight=maxf(snap,.65*carry) if repeat else snap
	center.z-=.066*long_jab*transfer_weight
	if head_cross:
		# Keep space for the rear elbow in the pocket. Transfer the last
		# few centimetres of weight only when reaching for a long cross.
		center.z+=.143*pocket*drive
		center.z-=.029*smoothstep(1.29,1.35,target_distance)*snap
	center.z+=load_up*.038
	center.z-=.054*carry
	center.x+=.043*side*carry
	yaw-=side*link_carry*carry
	if leg:
		center.x-=side*.143*chamber
		center.z-=(.182 if rear else .015)*chamber
		center.y+=(.078 if high else .045)*chamber
		var kicking=f.limb_index(id)
		var push=(stance[kicking]-BASE_FEET[kicking]).slide(Vector3.UP)
		center+=push.limit_length(.18)*.65*(1.-smoothstep(.18,.5,f.elapsed/f.MOVES[id][3]))
	# The action contains four one-second sections. Advance monotonically
	# even when a blocked limb is rewinding from its contact pose.
	var layer_time=-1.
	var replant=0.
	if f.link_from>=0 and not cancelled:
		var section=2 if repeat else (1 if hook else 0)
		layer_time=section+clampf(f.elapsed/f.MOVES[id][1],0,1)
	elif leg and not missed_high and not cancelled:
		var start=f.stopped_at if f.stopped_at>=0 else f.MOVES[id][3]*f.ACTIVE_END
		var end=start+(.42 if high else .34) if f.stopped_at>=0 else f.MOVES[id][1]
		replant=clampf((f.elapsed-start)/(end-start),0,1)
		layer_time=3.+replant
	var rotation_offset=Vector3.ZERO
	if layer_time>=0.:
		var shift=transfer.position_track_interpolate(hip_track,layer_time)-transfer.position_track_interpolate(hip_track,0.)
		rotation_offset=transfer.rotation_track_interpolate(spine_track,layer_time).get_euler()
		if leg and not rear:
			shift.x*=-1
			rotation_offset.y*=-1
			rotation_offset.z*=-1
		center+=shift
		yaw+=rotation_offset.y*.52
	var tilt=.28*chamber if high else 0.0
	var pelvis_basis=Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,tilt)
	if not leg or dt<=0 or id!=_pose_attack_state:
		kick_anchor_set=false
	transform=Transform3D.IDENTITY
	if missed_high:
		# Continue the existing hip rotation around the lead foot. The second
		# term compensates for local hip yaw returning to neutral.
		var through=smoothstep(f.ACTIVE_END,2.29,u)
		var peak=1.0-smoothstep(1.03,1.96,f.ACTIVE_END)
		rotation.y=(TAU-1.63*peak)*through+1.63*(peak-drive)
		var anchor=f.to_local(kick_anchor) if kick_anchor_set else BASE_FEET[0]+Vector3(-.055,0,-.20)
		position=anchor-basis*anchor
	for i in 2:
		var s=i*2-1
		var plant=stance[i]
		var lift_height=maxf(0,plant.y-BASE_FEET[i].y)
		var heel=gait.roll[i]
		if i==1 and not leg:
			heel=maxf(heel,(.056 if rear else .026)*drive+.009*hip_lead)
		plant.y=BASE_FEET[i].y+lift_height+heel
		if leg and s!=side:
			var step=smoothstep(.0,Footwork.TAKEOFF,u)*(1-smoothstep(1.68,2.28,u))*cancel
			plant.z-=(.018 if rear else .145)*step
			plant.x-=.042*step if rear else 0.
			# Place the forefoot before hip rotation. Hold it in world space
			# through impact, including facing updates during the recoil.
			var tip=gait.tips[i]
			if not kick_anchor_set and u>=Footwork.TAKEOFF and dt>0:
				kick_anchor=f.to_global(plant+tip)
				kick_anchor_set=true
			if kick_anchor_set:
				# Carry the real pivot back into locomotion instead of
				# dragging it to the neutral ankle on the way down.
				plant=plant.lerp(f.to_local(kick_anchor)-tip,cancel)
				if f.elapsed>=.65*f.MOVES[id][3]:
					gait.anchors[i]=f.to_global(plant+tip)
			plant.y=BASE_FEET[i].y+lift_height+.034*chamber
		if not leg or s!=side:
			var heading=TOE_YAW[i]
			if leg: heading+=(1.42 if high else (1.22 if rear else -.16))*chamber
			elif rear and s==1: heading+=drive*.61+.116*hip_lead
			elif hook and s==-1: heading-=drive*.32
			var height=plant.y-lift_height
			var pitch=-PI*.5-asin(clampf(height/BALL.length(),0,1))+atan2(.044,.178)
			var flat=Basis(Vector3.UP,TOE_YAW[i])*Basis(Vector3.RIGHT,-PI*.5)
			var turned=Basis(Vector3.UP,heading)*Basis(Vector3.RIGHT,pitch)
			plant+=(flat*BALL-turned*BALL).slide(Vector3.UP)
			legs[i][2].basis=turned
		stance[i]=plant
	# A retreating fighter cannot project the hips indefinitely beyond
	# the planted leg. Shorten the lean before forcing a deep squat.
	if id in [0,1,2,3] and gait.drive>.01:
		for i in 2:
			var socket=pelvis_basis*Vector3((i*2-1)*.098,0,0)
			var offset=(center+socket-stance[i]).slide(Vector3.UP)
			var vertical=.746-.11*level-stance[i].y
			var radius=sqrt(maxf(0.,.829*.829-vertical*vertical))
			center+=(offset.limit_length(radius)-offset)*smoothstep(0.,.3,gait.drive)
	for i in 2:
		var s=i*2-1
		var plant=stance[i]
		if not leg or s!=side or (u<Footwork.TAKEOFF and f.phase==f.Phase.LOAD):
			var delta=center+pelvis_basis*Vector3(s*.098,0,0)-plant
			# Preserve a soft knee even at the far end of a shuffle.
			var reach=.840 if leg else .829
			center.y=minf(center.y,center.y-delta.y+sqrt(maxf(.01,reach*reach-delta.x*delta.x-delta.z*delta.z)))
	hips.position=center
	hips.basis=pelvis_basis
	chest.position=center+Vector3.UP*.045
	var twist=-.38+side*(drive*(1.41 if rear else .72)-load_up*.17)+.105*shoulder_finish
	if head_cross:
		# Let the rear arm leave the cheek before squaring the shoulders.
		# A shorter cross needs less trunk rotation to keep the elbow inside.
		twist-=.28*pocket*drive
	if hook:
		# Shoulder turns through the pocket after the hips initiate the punch.
		var rotate=smoothstep(.15,1.07,u)*(1-smoothstep(1.09,1.93,u))*cancel
		twist=-.38+side*(rotate*(1.57 if rear else .79)-load_up*.25)
	var lean=-.15-.16*level-.09*drive-.075*cover
	lean-=.05*transfer_weight*long_jab
	if leg:
		twist=-.38+drive*(1.04 if rear else .16)
		lean=-.15+chamber*(.47 if high else .31)
	twist-=side*link_carry*carry+.052*gait.weight
	chest.rotation=gait.lean+rotation_offset+Vector3(lean+recoil.x,twist+recoil.y,side*(.42 if high else .21)*chamber*int(leg)+.045*sway)
	# Rotate around the upper neck, with the chin tucked and eyes on the opponent.
	var neck=chest.transform*Vector3(0,.627,-.012)
	head.rotation=Vector3(-.14-.14*cover,twist*.18,.04*sway)+head_spring
	head.position=neck+head.basis*Vector3(0,.101,-.017)+Vector3(-head_spring.y*.065,0,head_spring.x*.085)
	for i in 2:
		var s=i*2-1
		var hip=hips.transform*Vector3(.098*s,0,0)
		var foot=stance[i]
		var pivot=TOE_YAW[i]
		var knee_pole=Vector3.FORWARD.rotated(Vector3.UP,pivot)
		var pitch=-PI*.5
		var toe_follow=0.0
		if leg and side==s:
			var swing=chamber*smoothstep(Footwork.TAKEOFF,.47,f.elapsed/f.MOVES[id][3])
			if rear:
				# Swing the bent knee around first, then release the lower leg.
				var turn=smoothstep(.52 if high else .46,1.09,u)*(1-smoothstep(1.12,1.76,u))
				var angle=lerpf(1.47,-.28,turn)
				var arc=Vector3(sin(angle),0,-cos(angle))
				var radius=lerpf(.43,.556 if high else .825,smoothstep(.54,.97,u)*(1-smoothstep(1.11,1.57,u)))
				# Lift outside the guard before turning across the head.
				var rise=smoothstep(.25,.79,u) if high else smoothstep(.32,.90,u)
				var height=lerpf(-.30,.642 if high else .26,rise*(1-smoothstep(1.16,1.73,u)))
				foot=foot.lerp(hip+arc*radius+Vector3.UP*height,swing)
				if high:
					# Aim across the near cheek. The leg solver still enforces physical reach.
					var target=f.aim+Vector3(.012,-.028,.065)
					var track=smoothstep(.46,.93,u)*(1.0-smoothstep(1.09,1.61,u))*cancel
					target.x+=.22*(1.0-smoothstep(.55,1.02,u))
					foot=foot.lerp(target,track)
				knee_pole=knee_pole.lerp(Vector3(-cos(angle),.62,-sin(angle)),swing)
				pivot=lerpf(pivot,-angle-.26,swing)
				pitch+=swing*(-.22+.39*turn)
				toe_follow=swing
			else:
				var folded=hip+Vector3(-.03,-.21,-.35)
				foot=foot.lerp(folded,swing)
				var extend=smoothstep(.55,1,u)*(1-smoothstep(1.08,1.55,u))*cancel
				foot=foot.lerp(Vector3(.01,1.115,-1.15),extend)
				knee_pole=knee_pole.lerp(Vector3(-.04,.94,-1),swing)
				pitch+=.92*extend
				pivot*=1-extend
		else:
			knee_pole=legs[i][2].basis.y.slide(Vector3.UP).normalized()
		var ankle=solve(legs[i],hip,foot,knee_pole,.442,.41,true)
		var foot_basis=Basis(Vector3.UP,pivot)*Basis(Vector3.RIGHT,pitch) if leg and side==s else legs[i][2].basis
		if high and toe_follow>0:
			# Keep the ankle on the knee hinge as the shin rolls through the kick.
			var pointed=legs[i][1].basis*Basis(Vector3.RIGHT,.48)
			foot_basis=foot_basis.slerp(pointed,toe_follow)
		elif toe_follow>0:
			# During the roundhouse the toes trail the shin through the arc.
			var shin=legs[i][1].basis.y.normalized()
			var correction=Quaternion(foot_basis.y,shin)
			foot_basis=Basis(Quaternion.IDENTITY.slerp(correction,toe_follow))*foot_basis
		legs[i][2].basis=foot_basis
		if leg and s==side:
			kick_pos=ankle+legs[i][2].basis.y*.155
		var shoulder=_shoulder(i)
		# Range-finding lead at upper chest height, rear hand just below
		# the jaw. Only a deliberate high block closes the centre lane.
		var rest=Vector3(-.18,-.204,-.36) if i==0 else Vector3(.157,-.142,-.142)
		rest.y+=.014*sin(f.breath+i)
		var shield=Vector3(.078*s,.016,-.208 if i==0 else -.181)
		var low_shield=Vector3(.136*s,-.30,-.24)
		var fist=neck+rest.lerp(shield,cover).lerp(low_shield,shell)
		fist+=Vector3(.047*s,-.22,.07)*stagger
		var pole=Vector3(s*.285,-1,.18)
		var active=not leg and id>=0 and s==side
		var hook_weight=0.
		if active:
			var y=1.216 if f.low else (1.512 if straight else 1.536)
			if hook:
				# Sweep around the shoulder on a compact arc. Keep the elbow bent
				# even on a whiff, with the glove travelling inward past the cheek.
				hook_weight=smoothstep(.04,.65,u)*(1-smoothstep(1.06,1.85,u))*cancel
				var sweep=smoothstep(.32,1.18,u)
				var theta=lerpf(1.02,-.42,sweep)
				var radius=clampf(target_distance-.66,.302,.408)
				var offset=Vector3(s*sin(theta)*radius,0,-cos(theta)*radius)
				var goal=shoulder+offset
				# The glove sits 10 cm beyond the wrist. Compensate for
				# forearm pitch as the elbow opens so the knuckles stay level.
				var chin=neck.y-.058
				goal.y=lerpf(chin,1.16 if f.low else 1.51,smoothstep(.28,.82,u))
				fist.y=lerpf(fist.y,chin,smoothstep(0,.18,u)*(1.-smoothstep(1.15,1.8,u))*cancel)
				fist=fist.lerp(goal,hook_weight)
				var flare=smoothstep(.12,.68,u)*(1-smoothstep(1.05,1.77,u))*cancel
				pole=pole.lerp(Vector3(s,.36 if not f.low else -.15,.03),flare)
			else:
				if straight:
					# Open the elbow forward as the shoulder rolls up. Keep
					# the knuckles below the eye line until the last third.
					pole=pole.lerp(Vector3(s,-.43 if rear else -.48,.04),roll)
					snap=smoothstep(.18 if rear else .23,1.,u)*(1.-smoothstep(1.04,1.76,u))*cancel
				if repeat and carry>0 and f.stopped_at<0:
					# Reload from the previous glove apex, even after a short contact.
					var pump=1.-smoothstep(.48,.97,u)
					fist=fist.lerp(Vector3(.075*s,y-.046,reload_z),pump)
					snap=smoothstep(.47,1.,u)
				var line=-.04 if straight else .012*s
				# Avoid hitting the IK extension limit halfway through a
				# long jab. Reach the end of the arm as the shoulder turns.
				var limit=1.020 if head_cross else (1.027 if head_jab else 1.28)
				var reach=clampf(target_distance-.21,.56,limit)
				var rest_height=fist.y
				fist=fist.lerp(Vector3(line,y,-reach),snap)
				if straight:
					# At short range the hand has less time to clear the chest.
					var gather=1.-smoothstep(.88,1.35,target_distance)
					var rise=smoothstep(.22-.19*gather,.91-.38*gather,u)*(1.-smoothstep(1.05,1.84,u))*cancel
					fist.y=lerpf(rest_height,y,rise)
				if id==0 and f.phase==f.Phase.RECOVER and f.lead_extent<0 and not f.interrupt:
					var tuck=smoothstep(f.release_time(),f.MOVES[id][1]-.015,f.elapsed)
					fist.z=lerpf(minf(fist.z,f.lead_extent+.14),fist.z,tuck)
		elif leg and s==side:
			var arm_swing=chamber*(1.-smoothstep(.0,.44,replant))
			fist=fist.lerp(shoulder+Vector3(s*.125,-.24,-.257),arm_swing)
			pole=pole.lerp(Vector3(s*.66,-.81,.25),arm_swing)
		else:
			# Bring the free hand back to the cheek during an attack.
			fist=fist.lerp(neck+Vector3(.145*s,-.064,-.148),drive*(1.-cover))
		if not active and carry>0:
			fist.y+=.045*carry
			fist.z+=.048*carry
		if leg and s!=side:
			# Leave the lead glove out as a frame until the knee folds.
			fist+=Vector3(-s*.044,.025,-.116)*chamber*(1.-smoothstep(.0,.46,replant))
		var wrist=solve(arms[i],shoulder,fist,pole,.315,.269)
		var dir=(wrist-arms[i][1].position).normalized()
		# Keep the knuckle path level even when the elbow flares early
		# or the linked torso dip changes the forearm angle.
		if hook_weight>0. and not f.low:
			fist.y+=(1.513-wrist.y-dir.y*.102)*hook_weight
			wrist=solve(arms[i],shoulder,fist,pole,.315,.269)
			dir=(wrist-arms[i][1].position).normalized()
		var turn=s*1.12*(1.0-(snap*(.55 if hook else 1.0) if active else 0.0))
		arms[i][2].quaternion=Quaternion(Vector3.UP,dir)*Quaternion(Vector3.UP,turn)
		if active:
			hand_pos=wrist+dir*f.glove_center(id)
	if not outgoing.is_empty():
		blend_link(dt)
	elif not _pose_transition_from.is_empty() and _pose_transition_elapsed < _pose_transition_duration:
		_pose_transition_elapsed = minf(_pose_transition_duration, _pose_transition_elapsed + dt)
		_blend_pose(_pose_transition_from, smoothstep(0.0, 1.0, _pose_transition_elapsed / _pose_transition_duration), _blend_plants)
		if _pose_transition_elapsed >= _pose_transition_duration:
			_pose_transition_from.clear()
	if id>=0:
		var limb=legs[f.limb_index(id)] if leg else arms[f.limb_index(id)]
		striking_point=limb[2].transform*Vector3(0,.155 if leg else f.glove_center(id),0)
	_pose_state_initialized = true
	_pose_attack_state = f.attack
	_pose_guard_state = f.guard
	_pose_low_guard_state = f.low_guard
	_pose_interrupt_state = f.interrupt
	lower.follow(self)

func _capture_pose() -> Array[Transform3D]:
	var snapshots: Array[Transform3D] = []
	for node in _pose_nodes():
		snapshots.append(node.transform)
	return snapshots

func _blend_pose(source: Array[Transform3D], weight: float, plant_feet:=true) -> void:
	var nodes := _pose_nodes()
	for i in mini(nodes.size(), source.size()):
		var node: Node3D = nodes[i]
		var from: Transform3D = source[i]
		var target: Transform3D = node.transform
		var from_rotation := from.basis.orthonormalized().get_rotation_quaternion()
		var target_rotation := target.basis.orthonormalized().get_rotation_quaternion()
		node.position = from.origin.lerp(target.origin, weight)
		node.quaternion = from_rotation.slerp(target_rotation, weight)
		node.scale = from.basis.get_scale().lerp(target.basis.get_scale(), weight)
		if plant_feet and i in [8,14]:
			# Retain heel pitch and yaw velocity through the handoff while
			# pivoting about the current, world-anchored ball of the foot.
			node.position=target*BALL-node.basis*BALL

	# Position interpolation shortens a rotating chain. Rebuild each hinge
	# around the blended wrist/ankle and the current shoulder/hip sockets.
	for i in 2:
		var side=i*2-1
		# _pose_nodes stores six limb transforms per side. Carry each
		# shoulder from the actual outgoing arm through a combo or interrupt.
		var socket=source[1].affine_inverse()*source[3+i*6].origin
		var shift=CLAVICLE[i]
		var start=clampf((socket-SOCKET[i]).dot(shift)/shift.length_squared(),0.,1.)
		torso.set_blend_shape_value(i,lerpf(start,torso.get_blend_shape_value(i),weight))
		var shoulder=_shoulder(i)
		var hip=hips.transform*Vector3(.098*side,0,0)
		var arm=arms[i]
		var leg=legs[i]
		var wrist=solve(arm,shoulder,arm[2].position,arm[1].position-shoulder,.315,.269)
		var aim=(wrist-arm[1].position).normalized()
		arm[2].basis=Basis(Quaternion(arm[2].basis.y.normalized(),aim))*arm[2].basis
		solve(leg,hip,leg[2].position,leg[1].position-hip,.442,.41,true)

func _pose_nodes() -> Array[Node3D]:
	var nodes: Array[Node3D] = [hips, chest, head]
	for i in 2:
		nodes.append(arms[i][0])
		nodes.append(arms[i][1])
		nodes.append(arms[i][2])
		nodes.append(legs[i][0])
		nodes.append(legs[i][1])
		nodes.append(legs[i][2])
	return nodes

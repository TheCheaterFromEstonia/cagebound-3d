extends Node3D
# Segmented Blender mesh in metres, local forward -Z. Joint origins are in fighter space.
static var shapes := {}
var chest := Node3D.new()
var hips := Node3D.new()
var lower = preload("res://lower_body.gd").new()
var head := MeshInstance3D.new()
var head_spring := Vector3.ZERO
var head_speed := Vector3.ZERO
var injuries := Vector2.ZERO
var facial_skin: ShaderMaterial

func clear_face():
	injuries=Vector2.ZERO
	if facial_skin:
		facial_skin.set_shader_parameter("injury",injuries)

func mark_face(local_x,damage):
	var side=0 if local_x<0 else 1
	injuries[side]=minf(1,injuries[side]+damage/34.0)
	if facial_skin:
		facial_skin.set_shader_parameter("injury",injuries)
var cancel := 1.0
var cancelled := false
var cancel_u := 0.0
var last_u := 0.0
var shell := 0.0
var anchors := []
var swing_leg := -1
var step_time := 0.0
var step_duration := 0.0
var step_from := Vector3.ZERO
var last_root := Vector3.ZERO
var foot_offsets := [Vector3.ZERO,Vector3.ZERO]
const BASE_FEET = [Vector3(-.174,.044,-.218),Vector3(.174,.044,.208)]
const TOE_YAW = [.07,-.53]
var _pose_state_initialized := false
var _pose_attack_state := -2
var _pose_guard_state := false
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
	anchors.clear()
	swing_leg=-1
	phase=0
	foot_offsets=[Vector3.ZERO,Vector3.ZERO]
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
var phase := 0.0
var lift := 0.0
var cover := 0.0
var kick_pos := Vector3.ZERO
var hand_pos := Vector3.ZERO
var recoil := Vector2.ZERO
var velocity := Vector2.ZERO
var target_distance := 1.4
var striking_point := Vector3.ZERO
var max_error := 0.0

func paint(col,rough=.7):
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(col)
	m.roughness=rough
	return m

func load_shapes():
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
	loaded["head"]=face.meshes[0].mesh.get_mesh()
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://striker.json"))
	var parts = ["arm","forearm","foot","tape","torso"]
	if not data is Dictionary or not data.has_all(parts):
		push_error("Missing or incomplete striker.json")
		return false
	var garment = JSON.parse_string(FileAccess.get_file_as_string("res://lower_body.json"))
	if not garment is Dictionary or not garment.has_all(["shorts","legs"]):
		push_error("Missing lower_body.json. Rebuild with node tools/lower_body.mjs.")
		return false
	loaded["lower"]=garment
	for id in parts:
		var s = data[id]
		var arrays = []
		arrays.resize(Mesh.ARRAY_MAX)
		for pair in [[Mesh.ARRAY_VERTEX,s.v],[Mesh.ARRAY_NORMAL,s.n]]:
			var pts=PackedVector3Array()
			for p in pair[1]:
				var point=Vector3(p[0],p[1],p[2])
				if id=="foot" and pair[0]==Mesh.ARRAY_VERTEX:
					# +Y is along the toes. Local Z becomes height in a flat plant.
					var sole=clampf(-point.z/.020,0,1)
					var pad=smoothstep(.067,.136,point.y)*(1-smoothstep(.178,.197,point.y))
					var heel=1.0-smoothstep(-.029,.018,point.y)
					point.z=lerpf(point.z,-.044,sole*sole*maxf(pad,heel))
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
		arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(s.i)
		var mesh = ArrayMesh.new()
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

func build(red):
	if shapes.is_empty() and not load_shapes():
		return false
	var skin = paint("955638" if red else "c58765",.62)
	
	var shorts = paint("531823" if red else "132841")
	var tape = paint("d51427" if red else "1474de")
	add_child(chest)
	add_child(hips)
	add_child(head)
	head.mesh=shapes["head"]
	head.scale=Vector3(1.11,1.02,1.04) if red else Vector3(1.035,1,1.02)
	for j in head.mesh.get_surface_count():
		var mat=head.mesh.surface_get_material(j).duplicate()
		var key=mat.resource_name.get_slice(".",0)
		if key=="Dermis":
			facial_skin=ShaderMaterial.new()
			facial_skin.shader=preload("res://facial_damage.gdshader")
			facial_skin.set_shader_parameter("tone",skin.albedo_color)
			head.set_surface_override_material(j,facial_skin)
			continue
		elif key=="Brow":
			mat.albedo_color=Color("2a1c17" if red else "513729")
		elif key=="Fade":
			mat.albedo_color=Color("30221c" if red else "543827")
		elif key in ["Crop","Roots","Umber","Tips"]:
			mat.albedo_color=mat.albedo_color.darkened(.24) if red else mat.albedo_color.lightened(.025)
		elif key in ["Vermilion","Concha"] and red:
			mat.albedo_color=mat.albedo_color.darkened(.3)
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		head.set_surface_override_material(j,mat)
	piece(chest,"torso",skin)
	add_child(lower)
	lower.build(shapes["lower"],skin,shorts)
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
		legs.append([thigh,calf,piece(self,"foot",skin)])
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

func step_feet(f,dt,speed):
	var stance=BASE_FEET.duplicate()
	var feet=[f.to_global(stance[0]),f.to_global(stance[1])]
	if anchors.is_empty() or dt==0:
		anchors=feet.duplicate()
		last_root=f.position
		return stance
	var travel=(f.position-last_root)/dt
	last_root=f.position
	if f.attack>=4 or (f.attack>=0 and speed<.08):
		# Ease the trailing shuffle into the strike's authored setup step.
		swing_leg=-1
		for i in 2:
			foot_offsets[i]=foot_offsets[i].move_toward(Vector3.ZERO,dt*1.6)
			stance[i]+=foot_offsets[i]
			anchors[i]=feet[i]
		return stance
	if swing_leg<0:
		var error0=feet[0].distance_to(anchors[0])
		var error1=feet[1].distance_to(anchors[1])
		if maxf(error0,error1)>.038:
			swing_leg=0 if error0>error1 else 1
			if absf(error0-error1)<.01:
				swing_leg=0 if travel.dot(feet[0]-feet[1])>=0 else 1
			step_from=anchors[swing_leg]
			step_duration=clampf(.23/(speed+.45),.10,.19)
			step_time=0
	if swing_leg>=0:
		step_time+=dt
		var t=minf(1,step_time/step_duration)
		var lead=(travel*step_duration*.48).limit_length(.112)
		var landing=feet[swing_leg]+lead
		anchors[swing_leg]=step_from.lerp(landing,smoothstep(0,1,t))
		anchors[swing_leg].y+=sin(t*PI)*.043
		if t>=1:
			swing_leg=-1
	for i in 2:
		# Maintain two tracks even when a lateral step reverses halfway through.
		var local=f.to_local(anchors[i])
		var sign_side=i*2-1
		local.x=sign_side*clampf(sign_side*local.x,.102,.325)
		local.z=sign_side*clampf(sign_side*local.z,.09,.364)
		foot_offsets[i]=(local-stance[i]).limit_length(.18)
		stance[i]+=foot_offsets[i]
	return stance

func animate(f,dt,speed):
	if f.interrupt or f.link_from<0 or dt<=0:
		outgoing.clear()
	if dt>0 and f.attack in [0,1,2,3]: last_pose=_capture_pose()
	pose_dt=dt
	if dt<=0:
		# Teleports and explicit pose samples must not inherit a previous blend.
		_pose_transition_from.clear()
		_pose_transition_elapsed=1.0
	elif outgoing.is_empty() and _pose_state_initialized and (f.attack != _pose_attack_state or f.guard != _pose_guard_state or f.low_guard != _pose_low_guard_state or f.interrupt != _pose_interrupt_state):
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
	phase += speed*dt*5.7
	lift=move_toward(lift,minf(speed,1),dt*8)
	cover=move_toward(cover,1 if f.guard else 0,dt*11)
	shell=move_toward(shell,1 if f.low_guard else 0,dt*10)
	velocity+=(-160*recoil-19*velocity)*dt
	recoil+=velocity*dt
	for j in 3:
		head_speed+=(-465*head_spring-29*head_speed)*(dt/3)
		head_spring+=head_speed*(dt/3)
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
	var sway=sin(phase)*lift+stagger*sin(f.rocked*6.2)
	var carry=0.
	var repeat=f.link_from==0 and id==0
	if f.link_from>=0 and not cancelled:
		carry=1.-smoothstep(.15,1.12,f.elapsed/f.MOVES[id][3])
		if repeat:
			drive=maxf(drive,.43*carry)
		else:
			drive=maxf(drive,.29*carry)
	var yaw=-.32+side*(drive*(1.63 if id>=5 else (.47 if not rear else .97))-load_up*.20)
	var level=drive if f.low and not leg else 0.0
	var center=Vector3(.018*sway,.819+.005*breathing-.013*absf(sway)-level*.110,.002)
	center.z-=drive*(.172 if hook else .14)
	center.z+=load_up*.038
	center.z-=.054*carry
	center.x+=.043*side*carry
	yaw-=side*link_carry*carry
	if leg:
		center.x-=side*.143*chamber
		center.z-=(.182 if rear else .015)*chamber
		center.y+=(.078 if high else .045)*chamber
	var tilt=.28*chamber if high else 0.0
	var pelvis_basis=Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,tilt)
	var stance=step_feet(f,dt,speed)
	transform=Transform3D.IDENTITY
	if missed_high:
		# Continue the existing hip rotation around the lead foot. The second
		# term compensates for local hip yaw returning to neutral.
		var through=smoothstep(f.ACTIVE_END,2.29,u)
		var peak=1.0-smoothstep(1.03,1.96,f.ACTIVE_END)
		rotation.y=(TAU-1.63*peak)*through+1.63*(peak-drive)
		var anchor=BASE_FEET[0]+Vector3(.07,0,-.07)
		position=anchor-basis*anchor
	for i in 2:
		var s=i*2-1
		var plant=stance[i]
		if hook and f.hook_stride>0:
			# Lift the lead foot with the step and keep the rear foot planted until recovery.
			var follow=smoothstep(.94,1.94,u)
			if i==0:
				plant.y+=.037*sin(PI*f.hook_progress)*cancel
			else:
				plant.z+=f.hook_stride*f.hook_progress*(1.0-follow)*cancel
				plant.y+=.035*sin(PI*follow)*cancel
		if i==1 and not leg:
			plant.y+=(.056 if rear else .026)*drive
		if leg and s!=side:
			# Short setup step onto the ball of the foot before turning the pelvis.
			var step=smoothstep(.0,.37,u)*(1-smoothstep(1.68,2.28,u))*cancel
			plant.z-=(.07 if rear else .17)*step
			plant.y+=.034*chamber
			plant.x+=.070*chamber if rear else 0.0
		stance[i]=plant
		if not leg or s!=side:
			var delta=center+pelvis_basis*Vector3(s*.098,0,0)-plant
			# Preserve a soft knee even at the far end of a shuffle.
			var reach=.840 if leg else .829
			center.y=minf(center.y,center.y-delta.y+sqrt(maxf(.01,reach*reach-delta.x*delta.x-delta.z*delta.z)))
	hips.position=center
	hips.basis=pelvis_basis
	chest.position=center+Vector3.UP*.045
	var twist=-.38+side*(drive*(1.41 if rear else .72)-load_up*.17)
	if hook:
		# Shoulder turns through the pocket after the hips initiate the punch.
		var rotate=smoothstep(.15,1.07,u)*(1-smoothstep(1.09,1.93,u))*cancel
		twist=-.38+side*(rotate*(1.57 if rear else .79)-load_up*.25)
	var lean=-.15-.16*level-.09*drive-.075*cover
	if leg:
		twist=-.38+drive*(1.04 if rear else .16)
		lean=-.15+chamber*(.47 if high else .31)
	twist-=side*link_carry*carry
	chest.rotation=Vector3(lean+recoil.x,twist+recoil.y,side*(.42 if high else .21)*chamber*int(leg)+.045*sway)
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
		if id>=0 and (not leg or s!=side):
			# Keep the ball of the foot on the mat as the heel rises.
			var ball_radius=Vector2(.178,.044).length()
			pitch-=asin(clampf(foot.y/ball_radius,0,1))-atan2(.044,.178)
		if leg and side==s:
			if rear:
				# Swing the bent knee around first, then release the lower leg.
				var turn=smoothstep(.52 if high else .46,1.09,u)*(1-smoothstep(1.12,1.76,u))
				var angle=lerpf(1.47,-.28,turn)
				var arc=Vector3(sin(angle),0,-cos(angle))
				var radius=lerpf(.43,.556 if high else .825,smoothstep(.54,.97,u)*(1-smoothstep(1.11,1.57,u)))
				# Lift outside the guard before turning across the head.
				var rise=smoothstep(.25,.79,u) if high else smoothstep(.32,.90,u)
				var height=lerpf(-.30,.642 if high else .26,rise*(1-smoothstep(1.16,1.73,u)))
				foot=foot.lerp(hip+arc*radius+Vector3.UP*height,chamber)
				if high:
					# Aim across the near cheek. The leg solver still enforces physical reach.
					var target=f.aim+Vector3(.012,-.028,.065)
					var track=smoothstep(.46,.93,u)*(1.0-smoothstep(1.09,1.61,u))*cancel
					target.x+=.22*(1.0-smoothstep(.55,1.02,u))
					foot=foot.lerp(target,track)
				knee_pole=knee_pole.lerp(Vector3(-cos(angle),.62,-sin(angle)),chamber)
				pivot=lerpf(pivot,-angle-.26,chamber)
				pitch+=chamber*(-.22+.39*turn)
				toe_follow=chamber
			else:
				var folded=hip+Vector3(-.03,-.21,-.35)
				foot=foot.lerp(folded,chamber)
				var extend=smoothstep(.55,1,u)*(1-smoothstep(1.08,1.55,u))*cancel
				foot=foot.lerp(Vector3(.01,1.115,-1.15),extend)
				knee_pole=knee_pole.lerp(Vector3(-.04,.94,-1),chamber)
				pitch+=.92*extend
				pivot*=1-extend
		else:
			if leg:
				pivot+=(1.42 if high else (1.22 if rear else -.16))*chamber
			elif rear and s==1:
				pivot+=drive*.61
			elif hook and s==-1:
				pivot-=drive*.32
			# Solve against the final toe heading, including punch pivots.
			knee_pole=Vector3.FORWARD.rotated(Vector3.UP,pivot)
		if not leg and id>=0 and f.hook_stride==0:
			# Pivot around the ball, compensating for heel lift.
			var ball=Vector3(0,.178,-.044)
			var flat=Basis(Vector3.UP,TOE_YAW[i])*Basis(Vector3.RIGHT,-PI*.5)
			var turned=Basis(Vector3.UP,pivot)*Basis(Vector3.RIGHT,pitch)
			foot+=(flat*ball-turned*ball).slide(Vector3.UP)
		var ankle=solve(legs[i],hip,foot,knee_pole,.442,.41,true)
		var foot_basis=Basis(Vector3.UP,pivot)*Basis(Vector3.RIGHT,pitch)
		if toe_follow>0:
			# During the roundhouse the toes trail the shin through the arc.
			var shin=legs[i][1].basis.y.normalized()
			var correction=Quaternion(foot_basis.y,shin)
			foot_basis=Basis(Quaternion.IDENTITY.slerp(correction,toe_follow))*foot_basis
		legs[i][2].basis=foot_basis
		if leg and s==side:
			kick_pos=ankle+legs[i][2].basis.y*.155
		var shoulder=chest.transform*Vector3(.194*s,.488,0)
		var fist=neck+Vector3(.145*s,(-.136 if i==0 else -.098)+.139*cover-.275*shell,-(.331 if i==0 else .213)+.061*cover)
		fist.y+=.014*sin(f.breath+i)
		fist+=Vector3(.047*s,-.22,.07)*stagger
		var pole=Vector3(s*.285,-1,.18)
		var active=not leg and id>=0 and s==side
		if active:
			var y=1.216 if f.low else 1.536
			if hook:
				# Sweep around the shoulder on a compact arc. Keep the elbow bent
				# even on a whiff, with the glove travelling inward past the cheek.
				var arc_weight=smoothstep(.04,.65,u)*(1-smoothstep(1.06,1.85,u))*cancel
				var sweep=smoothstep(.32,1.18,u)
				var theta=lerpf(1.02,-.42,sweep)
				var radius=clampf(target_distance-.66,.302,.408)
				var offset=Vector3(s*sin(theta)*radius,0,-cos(theta)*radius)
				var goal=shoulder+offset
				goal.y=y+(-.065 if f.low else .035)-.068*(1.0-sweep)
				fist=fist.lerp(goal,arc_weight)
				var flare=smoothstep(.12,.75,u)*(1-smoothstep(1.05,1.77,u))*cancel
				pole=pole.lerp(Vector3(s,.14 if not f.low else -.15,.03),flare)
			else:
				if repeat and carry>0 and f.stopped_at<0:
					# Reload from the previous glove apex, even after a short contact.
					var pump=1.-smoothstep(.48,.97,u)
					fist=fist.lerp(Vector3(.075*s,y-.046,reload_z),pump)
					snap=smoothstep(.47,1.,u)
				fist=fist.lerp(Vector3(.012*s,y,-clampf(target_distance-.21,.56,1.28)),snap)
				if id==0 and f.phase==f.Phase.RECOVER and f.lead_extent<0 and not f.interrupt:
					var tuck=smoothstep(f.release_time(),f.MOVES[id][1]-.015,f.elapsed)
					fist.z=lerpf(minf(fist.z,f.lead_extent+.14),fist.z,tuck)
		elif leg and s==side:
			fist=fist.lerp(shoulder+Vector3(s*.125,-.314,-.257),chamber)
			pole=pole.lerp(Vector3(s*.66,-.81,.25),chamber)
		else:
			fist.y+=.075*drive
			fist.z+=.035*drive
		if not active and carry>0:
			fist.y+=.075*carry
			fist.z+=.048*carry
		var wrist=solve(arms[i],shoulder,fist,pole,.315,.269)
		var dir=(wrist-arms[i][1].position).normalized()
		var turn=s*1.12*(1.0-(snap*(.55 if hook else 1.0) if active else 0.0))
		arms[i][2].quaternion=Quaternion(Vector3.UP,dir)*Quaternion(Vector3.UP,turn)
		if active:
			hand_pos=wrist+dir*.102
	if not outgoing.is_empty():
		blend_link(dt)
	elif not _pose_transition_from.is_empty() and _pose_transition_elapsed < _pose_transition_duration:
		_pose_transition_elapsed = minf(_pose_transition_duration, _pose_transition_elapsed + dt)
		_blend_pose(_pose_transition_from, smoothstep(0.0, 1.0, _pose_transition_elapsed / _pose_transition_duration))
		if _pose_transition_elapsed >= _pose_transition_duration:
			_pose_transition_from.clear()
	if id>=0:
		var limb=legs[f.limb_index(id)] if leg else arms[f.limb_index(id)]
		striking_point=limb[2].transform*Vector3(0,.155 if leg else .102,0)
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

func _blend_pose(source: Array[Transform3D], weight: float) -> void:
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

	# Position interpolation shortens a rotating chain. Rebuild each hinge
	# around the blended wrist/ankle and the current shoulder/hip sockets.
	for i in 2:
		var side=i*2-1
		var shoulder=chest.transform*Vector3(.194*side,.488,0)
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

extends SceneTree
var arena
var g
var failures=0
var dt=1./60.

func _initialize():
	run.call_deferred()

func check(ok,label):
	if not ok:
		failures+=1
		push_error(label)

func key(code):
	var e=InputEventKey.new()
	e.pressed=true
	e.keycode=code
	arena._input(e)

func setup():
	arena.corners()
	arena.banner=""
	arena.ended=false
	arena.player.hp=100
	arena.cpu.hp=100
	arena.cpu.position=arena.player.position+Vector3.RIGHT*1.1
	arena.face_opponent(1)
	arena.brain.rng.seed=123

func advance(count):
	for i in count:
		arena._physics_process(dt)

# Capsule clearances in metres, measured on the final solved limbs.
func arm_clearance(arm,leg):
	var hand=arm[2]
	var points=[arm[0].global_position,arm[1].global_position,hand.global_position,hand.to_global(Vector3.UP*.117)]
	var gap=INF
	var pad=INF
	for i in 3:
		for j in 2:
			var start=leg[j].global_position
			var end=leg[j+1].global_position
			var pair=Geometry3D.get_closest_points_between_segments(points[i],points[i+1],start,end)
			var radius=.058 if j else lerpf(.093,.066,start.distance_to(pair[1])/.442)
			var distance=pair[0].distance_to(pair[1])-radius-[.064,.052,.076][i]
			gap=minf(gap,distance)
			if i==2 and j==0: pad=distance
	return Vector2(gap,pad)

func check_shots():
	# Sample the actual pose, including the first tick and the landing handoff.
	for hz in [30,60,120]:
		for side in [1,-1]:
			for gap in [.86,1.30,1.71]:
				setup()
				arena.cpu.position=arena.player.position+Vector3.RIGHT*gap
				arena.face_opponent(1)
				if side==1: arena.cpu.energy=20
				g.shoot(arena,side)
				var shooter=g.fighter(arena,side).body
				var defender=g.fighter(arena,-side).body
				var feet=[defender.legs[0][2].global_position,defender.legs[1][2].global_position]
				var last=[]
				var max_speed=0.
				var worst=""
				var low_knee=1.
				var neck_ok=true
				var feet_ok=true
				var lock_ok=false
				var worst_clip=0.
				var closest_grip=INF
				var clip_time=0.
				var bend=0.
				var seated=false
				var min_y=1.
				var worst_y=""
				var samples=ceili(g.SHOT_POSE.FINISH*hz)+2
				for tick in samples:
					g.step(arena,1./hz)
					var sec=(tick+1.)/hz
					var points=[]
					for b in [shooter,defender]:
						var neck=b.chest.transform*Vector3(0,.627,-.012)
						neck_ok=neck_ok and b.head.position.distance_to(neck)<.115 and b.chest.to_local(b.head.global_position).y>.68
						for node in b._pose_nodes():
							points.append(node.global_position)
							if node.global_position.y<min_y:
								min_y=node.global_position.y
								worst_y="%d %.3f"%[points.size()-1,sec]
					if not last.is_empty():
						for j in points.size():
							var speed=points[j].distance_to(last[j])*hz
							if speed>max_speed:
								max_speed=speed
								worst="%d %.3f"%[j,sec]
					last=points
					if sec<=.4:
						for i in 2:
							feet_ok=feet_ok and defender.legs[i][2].global_position.distance_to(feet[i])<.012
					var hand_gap=0.
					for i in 2:
						var arm=shooter.arms[i]
						var clearance=arm_clearance(arm,defender.legs[1-i])
						bend=maxf(bend,rad_to_deg(arm[1].basis.y.angle_to(arm[2].basis.y)))
						hand_gap=maxf(hand_gap,clearance.y)
						if clearance.x<worst_clip:
							worst_clip=clearance.x
							clip_time=sec
					if sec>=.4 and sec<=.54:
						low_knee=minf(low_knee,shooter.legs[0][1].global_position.y)
						var outside=absf(defender.to_local(shooter.head.global_position).x)
						var wrap=0.
						for i in 2:
							wrap=maxf(wrap,shooter.arms[i][2].global_position.distance_to(defender.legs[1-i][1].global_position))
						if outside>.24 and wrap<.22: lock_ok=true
					if sec>=.47 and sec<=.69: closest_grip=minf(closest_grip,hand_gap)
					if sec>=.90 and sec<.99 and defender.hips.position.y<.20 and defender.head.position.y>.45: seated=true
				var label="%d Hz side %d %.2f m"%[hz,side,gap]
				check(bend<55.,label+" excessive wrist bend %.1f"%bend)
				check(worst_clip>=-.001 and closest_grip<.02,label+" arm clearance %.4f m at %.3f s, grip gap %.3f m"%[worst_clip,clip_time,closest_grip])
				check(neck_ok,label+" head attachment")
				check(feet_ok,label+" defender plant")
				check(lock_ok and low_knee<.095,label+" outside head, knee and leg capture")
				check(seated and g.state==g.DOWN and defender.head.position.y<.21,label+" seated roll to guard")
				check(max_speed<11. and min_y>.02,label+" peak %.2f m/s at %s, minimum height %.3f at %s"%[max_speed,worst,min_y,worst_y])
	print("Double-leg entries tested at 30, 60 and 120 Hz, both roles and three ranges.")

func check_sprawls():
	for hz in [30,60,120]:
		for when in [.29,.33,.36,.39,.42,.45,.48,.51]:
			setup()
			g.shoot(arena,-1)
			for k in roundi(when*hz): g.step(arena,1./hz)
			g.handle(arena,KEY_T)
			var clip=0.
			var tick=0
			for k in ceili(.64*hz):
				g.step(arena,1./hz)
				for i in 2:
					var d=arm_clearance(arena.cpu.body.arms[i],arena.player.body.legs[1-i]).x
					if d<clip:
						clip=d
						tick=k+1
			if clip<-.001: print("Sprawl ",hz," ",when," ",snappedf(clip,.001)," t ",float(tick)/hz)
			check(g.state==g.STANDING and clip>=-.001,"Sprawl release %.3f m at %d Hz, input %.2f s"%[clip,hz,when])

func position_at(pos,controller):
	setup()
	g.top=controller
	g.stage=pos
	g.heading=Basis.looking_at(g.fighter(arena,-controller).position.direction_to(g.fighter(arena,controller).position),Vector3.UP)
	g.anchor=Vector3.ZERO
	g.state=g.DOWN
	g.save_pose(arena)
	g.transition=1.
	g.cpu_wait=20
	g.POSE.down(arena,g)

func lock_input():
	for tick in 60:
		if g.sub==0 or arena.ended: return
		if g.lock_delay<=0: break
		advance(1)
	if g.sub!=0 and not arena.ended: key(g.command())

# Sample actual rigid mesh vertices and skin-weighted shorts and legs.
func body_samples(b):
	var samples=[]
	for part in [b.head,b.torso,b.arms[0][2].get_child(0),b.arms[1][2].get_child(0),b.lower.get_node("legs"),b.lower.get_node("shorts")]:
		for surface in part.mesh.get_surface_count():
			var data=part.mesh.surface_get_arrays(surface)
			var points=data[Mesh.ARRAY_VERTEX]
			var stride=maxi(1,points.size()/350)
			samples.append([part,points,data[Mesh.ARRAY_BONES],data[Mesh.ARRAY_WEIGHTS],stride])
	return samples

func sample_floor(b,samples,worst):
	for item in samples:
		var part=item[0]
		var transforms=[]
		if part.skin:
			for j in part.skin.get_bind_count():
				transforms.append(b.lower.global_transform*b.lower.get_bone_pose(part.skin.get_bind_bone(j))*part.skin.get_bind_pose(j))
		var low=10.
		var xf=part.global_transform
		for k in range(0,item[1].size(),item[4]):
			var point=item[1][k]
			var y=0.
			if transforms.is_empty(): y=(xf*point).y
			else:
				for j in 4:
					var w=item[3][k*4+j]
					if w>0: y+=(transforms[item[2][k*4+j]]*point).y*w
			low=minf(low,y)
		worst[part.name]=minf(worst.get(part.name,10.),low)

func check_drag():
	var samples=[body_samples(arena.player.body),body_samples(arena.cpu.body)]
	for controller in [1,-1]:
		var worst={}
		position_at(g.GUARD,controller)
		g.heading=Basis(Vector3.UP,.723*controller)
		g.POSE.down(arena,g)
		g.start_move(arena,-controller,KEY_D)
		for frame in 220:
			g.step(arena,dt)
			if g.moving>0:
				sample_floor(arena.player.body,samples[0],worst)
				sample_floor(arena.cpu.body,samples[1],worst)
			if g.attempt==0 and g.moving<=0: break
		var low=worst.values().min()
		print("Arm drag %d, lowest mesh sample %.4f m"%[controller,low])
		check(low>=-.002,"Arm drag below mat "+str(worst))
		check(g.stage==g.BACK and g.top==-controller,"Drag to back")

func check_routes():
	var count=0
	for pos in g.POSITIONS.size():
		for controller in [1,-1]:
			position_at(pos,controller)
			var options=g.links(1)
			for code in options:
				position_at(pos,controller)
				arena.cpu.energy=0
				var spec=options[code]
				key(code)
				check(g.attempt==1 and arena.player.energy<100,"Start "+spec[0])
				for k in 145:
					g.step(arena,dt)
					if g.state==g.STANDING or (g.state==g.DOWN and g.attempt==0 and g.moving<=0): break
				var owner=-controller if spec.size()>3 else controller
				check(g.top==owner and g.attempt==0 and g.moving<=0,"Ownership "+spec[0])
				if spec[1]==g.EXIT: check(not g.active(),"Exit "+str(pos))
				elif spec[1]==g.POST: check(g.raised==(controller==1),"Posture "+str(pos))
				else: check(g.stage==spec[1],"Complete "+spec[0])
				count+=1
				position_at(pos,-controller)
				g.start_move(arena,-1,code)
				g.step(arena,.12)
				key(code)
				check(g.attempt==0 and g.stage==pos and g.top==-controller and arena.cpu.energy<100 and arena.player.energy<100,"Counter "+spec[0])
	position_at(g.MOUNT,-1)
	key(KEY_S)
	check(g.attempt==0,"Pinned stand up")
	arena.player.energy=2
	key(KEY_A)
	check(g.attempt==0,"Exhausted sweep")
	position_at(g.HALF,1)
	g.start_move(arena,-1,KEY_D)
	key(KEY_A)
	key(KEY_D)
	check(g.attempt==-1 and g.misses==1,"Reject mashed keys")
	advance(15)
	key(KEY_D)
	check(g.attempt==0 and g.stage==g.HALF,"Correct a wrong direction")
	for pos in [g.TURTLE,g.BACK]:
		for power in [true,false]:
			position_at(pos,1)
			g.punch(arena,1,power)
			advance(42)
			check(arena.cpu.hp<100,"Ride contact %d %s"%[pos,power])
	position_at(g.GUARD,-1)
	g.raised=true
	arena.cpu.energy=0
	key(KEY_D)
	advance(48)
	check(not g.raised and g.top==-1 and g.stage==g.GUARD,"Break raised posture before arm drag")
	position_at(g.MOUNT,1)
	g.cpu_wait=.2
	key(KEY_J)
	advance(22)
	key(KEY_J)
	advance(9)
	check(g.striker==-1 or g.attempt==-1 or g.sub==-1,"Queued punches must give CPU a response")
	print("Checked ",count," routes for completion and matching CPU denials.")

func check_position_motion():
	for hz in [30,60,120]:
		var speed=0.
		var floor_y=1.
		var spacing=2.
		for pos in g.POSITIONS.size():
			for controller in [1,-1]:
				position_at(pos,controller)
				for code in g.links(1):
					position_at(pos,controller)
					if g.links(1)[code][1]<0: continue
					g.start_move(arena,1,code)
					g.deny_at=-1.
					var old={}
					for tick in hz*3:
						g.step(arena,1./hz)
						for b in [arena.cpu.body,arena.player.body]:
							for part in [b.head,b.hips,b.legs[0][1],b.legs[1][1],b.arms[0][1],b.arms[1][1],b.arms[0][2],b.arms[1][2],b.legs[0][2],b.legs[1][2]]:
								var loc=part.global_position
								floor_y=minf(floor_y,loc.y)
								speed=maxf(speed,loc.distance_to(old.get(part,loc))*hz)
								old[part]=loc
						spacing=minf(spacing,arena.player.body.head.global_position.distance_to(arena.cpu.body.head.global_position))
						if g.attempt==0 and g.moving<=0: break
					check(g.attempt==0 and g.moving<=0,"Motion timeout "+str(code))
		print("Ground %d Hz, lowest joint %.3f m, head spacing %.3f m, peak %.2f m/s"%[hz,floor_y,spacing,speed])
		check(floor_y>.054 and spacing>.21 and speed<10.,"Motion limits "+str(hz))

func check_pacing():
	var count=0
	for pos in g.POSITIONS.size():
		for owner in [1,-1]:
			position_at(pos,owner)
			for code in g.links(-1):
				position_at(pos,owner)
				g.start_move(arena,-1,code)
				advance(60)
				key(KEY_W if code!=KEY_W else KEY_A)
				advance(23)
				arena.player.energy=0
				key(code)
				check(g.attempt==0 and g.moving==0 and g.state==g.DOWN and g.stage==pos and g.top==owner and g.initiative>0,"Late counter "+str(pos)+" "+str(code))
				count+=1
	position_at(g.GUARD,1)
	g.raised=true
	g.start_move(arena,-1,KEY_D)
	advance(80)
	key(KEY_D)
	check(g.attempt==0 and g.raised,"Deny posture break")
	position_at(g.MOUNT,-1)
	g.start_move(arena,-1,KEY_W)
	advance(94)
	check(g.stage==g.BACK and g.moving>0,"Unanswered move must finish")
	position_at(g.SIDE,1)
	g.last_player_key=KEY_W
	key(KEY_W)
	advance(31)
	check(g.stage==g.SIDE and g.attempt==0 and g.initiative<0,"CPU reads repeated key")
	key(KEY_A)
	advance(110)
	check(g.stage==g.BACK,"Mix-up beats the read")
	position_at(g.BACK,-1)
	g.submit(arena,-1)
	key(g.command())
	advance(51)
	check(g.sub==0 and g.winner==0,"Early escape input buffered")
	for seed_value in [5,12987]:
		setup()
		arena.brain.rng.seed=seed_value
		arena.cpu.energy=35
		key(KEY_T)
		advance(ceili(g.SHOT_POSE.FINISH/dt)+260)
		check(g.decisions==0 and g.state==g.DOWN,"Quiet landing")
		advance(18)
		check(g.decisions==1 and g.attempt==-1 and g.direction==KEY_S,"First CPU decision")
		key(KEY_S)
		advance(207)
		check(g.decisions==1 and g.attempt==0,"Pause after denial")
		advance(17)
		check(g.decisions==2 and g.attempt==-1 and g.direction!=KEY_S,"CPU changes plan")
	print(count+1," late counter tests, deterministic CPU decisions, missed response and retry checks.")

func check_holds():
	for pos in g.HOLDS:
		for side in [1,-1]:
			var controller=-side if pos==g.GUARD else side
			var label=g.HOLDS[pos][0]+" "+str(side)+" "+str(pos)
			for escape in [false,true]:
				position_at(pos,controller)
				check(not g.can_submit(-side),"Illegal hold "+label)
				if side==1: key(KEY_G)
				else: g.submit(arena,side)
				check(g.sub==side,"Start hold "+label)
				if (side==1)!=escape:
					for k in (1 if escape else 3):
						lock_input()
						advance(1)
					advance(33)
				else:
					advance(134 if escape else 440)
				if escape:
					check(g.sub==0 and g.sub_wait>0 and not arena.ended and g.top==controller and g.stage==pos,"Escape "+label)
					g.submit(arena,side)
					check(g.sub==0,"Resubmit cooldown "+label)
				else:
					check(arena.ended and g.winner==side and g.finish_hold==g.HOLDS[pos][0] and g.finish_hold in arena.banner,"Finish "+label)
	position_at(g.TURTLE,1)
	key(KEY_G)
	check(g.sub==0,"No choke without back control")
	position_at(g.BACK,1)
	arena.player.energy=8
	key(KEY_G)
	check(g.sub==0,"No exhausted hold")
	print("Checked 5 hold entries for both sides, finishes and escapes.")

func run():
	physics_interpolation=false
	arena=load("res://Arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	g=arena.ground
	check_shots()
	check_sprawls()
	check_routes()
	check_drag()
	check_position_motion()
	check_pacing()
	check_holds()
	setup()
	arena.brain.blitz_cooldown=0
	advance(1)
	check(arena.brain.blitz_timer>0 and arena.cpu.attack==0,"Blitz opening")
	arena.cpu.stun=.15
	advance(1)
	check(arena.brain.blitz_timer==0 and arena.brain.blitz_cooldown>19,"Blitz interrupt")
	setup()
	g.shot_wait=0
	advance(23)
	check(g.state==g.SHOT and g.top==-1,"CPU shot")
	key(KEY_T)
	advance(10)
	check(g.stuffed and g.state==g.RISING and arena.player.body.hips.position.z>.08,"Sprawl hips")
	check(absf(arena.player.to_local(arena.cpu.body.head.global_position).x)>.24,"Sprawl head outside")
	advance(32)
	check(not g.active(),"Sprawl")
	setup()
	g.shot_wait=0
	advance(ceili(g.SHOT_POSE.FINISH/dt)+4)
	check(g.state==g.DOWN and g.top==-1,"Bottom")
	key(KEY_S)
	advance(85)
	check(not g.active(),"Guard escape")
	setup()
	arena.cpu.energy=25
	key(KEY_T)
	advance(ceili(g.SHOT_POSE.FINISH/dt)+4)
	check(g.state==g.DOWN and g.top==1 and arena.player.energy<80,"Shoot")
	for pos in 4:
		if pos>0:
			arena.cpu.energy=1
			key(KEY_W)
			advance(99)
		g.cpu_wait=20
		check(g.stage==pos,"Pass %d"%pos)
		for f in [arena.cpu,arena.player]:
			for chain in f.body.arms+f.body.legs:
				for joint in chain:
					check(joint.position.is_finite() and joint.global_position.y>.054,"Mat clip %s %d %s"%[f.name,pos,joint.global_position])
		for side in [1,-1]:
			for power in [true,false]:
				var defender=g.fighter(arena,-side)
				var hp=defender.hp
				if side==1: key(KEY_K if power else KEY_J)
				else: g.punch(arena,-1,power)
				advance(62 if side==-1 else 42)
				check(defender.hp<hp,"Ground contact stage %s side %s heavy %s"%[pos,side,power])
	g.cpu_wait=20
	key(KEY_G)
	for i in 8:
		if arena.ended: break
		lock_input()
		advance(1)
	check(arena.ended and g.winner==1 and g.finish=="SUBMISSION","Player finish")
	key(KEY_ENTER)
	check(not g.active() and arena.player.hp==100 and not arena.ended,"Rematch")
	setup()
	g.shot_wait=0
	advance(ceili(g.SHOT_POSE.FINISH/dt)+4)
	g.stage=2
	g.submit(arena,-1)
	for i in 3:
		if g.sub==0: break
		lock_input()
		advance(1)
	check(g.sub==0 and not arena.ended,"Submission defense")
	g.sub_wait=0.
	g.submit(arena,-1)
	advance(440)
	check(arena.ended and g.winner==-1,"CPU finish")
	setup()
	g.shot_wait=0
	advance(ceili(g.SHOT_POSE.FINISH/dt)+4)
	arena.player.hp=.1
	g.punch(arena,-1,true)
	advance(33)
	check(arena.ended and g.finish=="TKO","TKO")
	setup()
	g.shot_wait=0
	advance(ceili(g.SHOT_POSE.FINISH/dt)+4)
	arena.seconds=.001
	advance(1)
	key(KEY_ENTER)
	check(not g.active() and arena.round_no==2,"Round reset")
	print("DECISION TEST: blitz, sprawl, guard, 16 strikes, submissions, TKO, round reset. Failures ",failures)
	arena.queue_free()
	await process_frame
	quit(int(failures>0))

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

func timed(code):
	for i in 145:
		if absf(g.cursor-g.center)<g.width*.8 and g.cooldown<=0 and g.transition>=1: break
		advance(1)
	key(code)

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
					if sec>=.4 and sec<=.54:
						low_knee=minf(low_knee,shooter.legs[0][1].global_position.y)
						var outside=absf(defender.to_local(shooter.head.global_position).x)
						var wrap=0.
						for i in 2:
							wrap=maxf(wrap,shooter.arms[i][2].global_position.distance_to(defender.legs[1-i][1].global_position))
						if outside>.24 and wrap<.22: lock_ok=true
					if sec>=.90 and sec<.99 and defender.hips.position.y<.20 and defender.head.position.y>.45: seated=true
				var label="%d Hz side %d %.2f m"%[hz,side,gap]
				check(neck_ok,label+" head attachment")
				check(feet_ok,label+" defender plant")
				check(lock_ok and low_knee<.095,label+" outside head, knee and leg capture")
				check(seated and g.state==g.DOWN and defender.head.position.y<.21,label+" seated roll to guard")
				check(max_speed<11. and min_y>.02,label+" peak %.2f m/s at %s, minimum height %.3f at %s"%[max_speed,worst,min_y,worst_y])
	print("Double-leg entries tested at 30, 60 and 120 Hz, both roles and three ranges.")

func run():
	physics_interpolation=false
	arena=load("res://Arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	g=arena.ground
	check_shots()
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
	timed(KEY_Q)
	advance(42)
	check(not g.active(),"Guard escape")
	setup()
	arena.cpu.energy=25
	key(KEY_T)
	advance(ceili(g.SHOT_POSE.FINISH/dt)+4)
	check(g.state==g.DOWN and g.top==1 and arena.player.energy<80,"Shoot")
	for pos in 4:
		if pos>0:
			timed(KEY_T)
			advance(23)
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
				advance(42)
				check(defender.hp<hp,"Ground contact stage %s side %s heavy %s"%[pos,side,power])
	g.cpu_wait=20
	key(KEY_G)
	for i in 8:
		if arena.ended: break
		timed(KEY_G)
		advance(1)
	check(arena.ended and g.winner==1 and g.finish=="SUBMISSION","Player finish")
	key(KEY_ENTER)
	check(not g.active() and arena.player.hp==100 and not arena.ended,"Rematch")
	setup()
	g.shot_wait=0
	advance(ceili(g.SHOT_POSE.FINISH/dt)+4)
	g.stage=2
	g.submit(-1)
	for i in 3:
		if g.sub==0: break
		timed(KEY_G)
		advance(1)
	check(g.sub==0 and not arena.ended,"Submission defense")
	g.submit(-1)
	advance(340)
	check(arena.ended and g.winner==-1,"CPU finish")
	setup()
	g.shot_wait=0
	advance(ceili(g.SHOT_POSE.FINISH/dt)+4)
	arena.player.hp=.1
	g.punch(arena,-1,true)
	advance(25)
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

extends SceneTree
var scene
var failures=0

func check(ok,label):
	if not ok:
		failures+=1
		push_error(label)

func _initialize():
	run.call_deferred()

func run():
	physics_interpolation=false
	scene=load("res://Arena.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var a=scene.player
	var b=scene.cpu
	var dt=1.0/60
	for case in 14:
		var id=case%7
		for dist in [.82,1.05,1.25,1.4,1.55,1.85]:
			scene.corners()
			a.position=Vector3.ZERO
			b.position=Vector3(0,0,-dist)
			scene.face_opponent(1)
			a.opponent_distance=dist
			a.pose(0,0)
			b.pose(0,0)
			a.start(id)
			var zone=-1
			var overlap=0.
			for i in 90:
				a.tick(dt,false)
				if a.attack<0: break
				if case>=7:
					scene.advance(b,Vector3(.32,0,.24),dt)
					b.pose(dt,.98)
				scene.advance(a,Vector3(.25,0,-.35) if case>=7 else Vector3.ZERO,dt)
				scene.face_opponent(dt)
				a.track_head(b)
				a.pose(dt,0)
				var e=a.sample_contact(b,dt)
				a.stop_at_surface(b,e)
				if not e.is_empty():
					a.landed=true
					zone=e.zone
				for k in a.probes():
					for j in 3:
						overlap=maxf(overlap,a.HURT_RADII[j]+a.probe_radius()-k.distance_to(b.targets()[j]))
			check(overlap<.009,"Penetration %s m, case %d at %s" % [overlap,case,dist])
			if case==6:
				check(zone==(1 if dist==.82 else (-1 if dist>1.55 else 0)),"Kick at %s m hit zone %d"%[dist,zone])
			if case==7:
				check(a.position.length()>.1,"Punch movement locked")
	var end=Vector3.RIGHT*2
	check((end+a.surface_push(-end,end,.20)).x<-.199,"Fast crossing")
	print("DECISION TEST: 84 striking scenarios and swept crossing, failures ",failures)
	for x in [-2.2,-1.,0.,1.,2.2]:
		scene.corners()
		a.ragdoll.begin(a.body,Vector3(x,0,2.6))
		for j in 160:
			a.ragdoll.step(a.body,dt)
		var wrists=a.body.arms[0][2].position.distance_to(a.body.arms[1][2].position)
		var feet=a.body.legs[0][2].position.distance_to(a.body.legs[1][2].position)
		var height=a.body.head.global_position.y
		print("DECISION TEST: KO ",x," height ",height," wrist gap ",wrists," ankle gap ",feet)
		check(height>.07 and height<.27 and wrists>.30 and feet>.16,"KO spacing at %s"%x)
	a.body.mark_face(-.04,18)
	check(a.body.injuries.x>.5 and b.body.injuries==Vector2.ZERO,"Isolated facial damage")
	a.body.clear_face()
	check(a.body.injuries==Vector2.ZERO,"Reset injuries")
	var mix=scene.audio
	if mix.takes.is_empty(): mix._load_crowd_bed()
	check(mix.takes.size()==4,"Crowd stream load")
	for take in mix.takes: check(take.get_length()>14.9,"Short crowd take")
	var bed=mix.beds[0].stream
	mix.swell(.8,true)
	for j in 365: mix._process(dt)
	check(mix.beds[0].stream!=bed and mix.surge>0,"Crowd crossfade and surge")
	bed=null
	scene.queue_free()
	await create_timer(.18).timeout
	print("DECISION TEST: exchange failures ",failures)
	quit(int(failures>0))

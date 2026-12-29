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

func run():
	physics_interpolation=false
	arena=load("res://Arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	g=arena.ground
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
	advance(42)
	check(not g.active(),"Sprawl")
	setup()
	g.shot_wait=0
	advance(48)
	check(g.state==g.DOWN and g.top==-1,"Bottom")
	timed(KEY_Q)
	advance(42)
	check(not g.active(),"Guard escape")
	setup()
	arena.cpu.energy=25
	key(KEY_T)
	advance(48)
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
	advance(48)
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
	advance(48)
	arena.player.hp=.1
	g.punch(arena,-1,true)
	advance(25)
	check(arena.ended and g.finish=="TKO","TKO")
	setup()
	g.shot_wait=0
	advance(48)
	arena.seconds=.001
	advance(1)
	key(KEY_ENTER)
	check(not g.active() and arena.round_no==2,"Round reset")
	print("DECISION TEST: blitz, sprawl, guard, 16 strikes, submissions, TKO, round reset. Failures ",failures)
	arena.queue_free()
	await process_frame
	quit(int(failures>0))

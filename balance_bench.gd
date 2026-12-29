extends SceneTree
# Fixed-input standing benchmark. No takedowns, career data or manual controls.
var arena
var counts=[0,0,0,0,0,0,0]
var ends=[0,0,0,0]
var dt=1./60.
var held={}

func _initialize():
	run.call_deferred()

func hold(code,down):
	if held.get(code,false)==down: return
	var e=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	e.shift_pressed=down and code==KEY_SHIFT
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	held[code]=down

func bout(n):
	var a=arena.player
	var b=arena.cpu
	a.hp=100
	b.hp=100
	arena.round_no=1
	arena.score=0
	arena.ended=false
	for r in 3:
		seed(500+n*3+r)
		arena.corners()
		arena.banner=""
		arena.angle=0
		arena.ground.shot_wait=99
		arena.brain.rng.seed=1234+n*3+r
		arena.brain.blitz_cooldown=21+n
		arena.brain.choice_left=.4
		arena.brain.preferred_side=1
		for i in 3602:
			var d=a.position.distance_to(b.position)
			var beat=i%(94+7*(n%4))
			hold(KEY_D,d>1.16)
			hold(KEY_SHIFT,beat>=59 and beat<83)
			if beat==0 and d<1.38: a.request(0)
			if beat==10 and a.attack==0: a.request(1)
			if beat==26 and a.attack==1 and d<1.1: a.request(2)
			var old=b.attack
			var elapsed=b.elapsed
			arena._physics_process(dt)
			if b.attack>=0 and (old!=b.attack or b.elapsed<elapsed):
				counts[b.attack]+=1
			if arena.banner!="": break
		if arena.ended:
			var ending=r if minf(a.hp,b.hp)<=0 else 3
			ends[ending]+=1
			print("BOUT ",n," R",r+1," %.1fs  player %.1f  CPU %.1f"%[60.-arena.seconds,a.hp,b.hp])
			return

func run():
	physics_interpolation=false
	arena=load("res://Arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	for n in 8: bout(n)
	hold(KEY_D,false)
	hold(KEY_SHIFT,false)
	print("OUTCOMES (R1 R2 R3 decision) ",ends," CPU ATTEMPTS ",counts)
	arena.queue_free()
	await process_frame
	quit()

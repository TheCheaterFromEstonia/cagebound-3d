extends SceneTree

var arena
var failures=0
var checks=0

func _initialize():
	run.call_deferred()

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		if failures<=10: push_error(label)

func reset():
	arena.player.hp=100
	arena.cpu.hp=100
	arena.corners()
	arena.banner=""

func incoming(id,power=1.,zone=0,counter=false,blocked=false):
	return {"move":id,"zone":zone,"counter":counter,"blocked":blocked,"power":power}

func straight(range_m,speed,rate,move=0):
	reset()
	var a=arena.player
	var b=arena.cpu
	var dt=1./rate
	a.position=Vector3.ZERO
	b.position=Vector3.FORWARD*range_m
	arena.face_opponent(1)
	a.opponent_distance=range_m
	a.pose(0.,0.)
	b.pose(0.,0.)
	b.travel=Vector3.BACK*speed
	a.start(move)
	for frame in rate:
		a.tick(dt,false)
		if a.attack<0:break
		b.position+=b.travel*dt
		b.pose(dt,absf(speed))
		a.pose(dt,0.)
		var e=a.sample_contact(b,dt)
		a.stop_at_surface(b,e)
		if not e.is_empty():
			a.landed=true
			arena.contact(a,b,e)
			return 100.-b.hp
	return 0.

func rock_checks():
	var f=arena.player
	seed(176)
	var count=0
	for i in 2000:
		f.hp=100
		f.rocked=0.
		f.guard=true
		f.low_guard=true
		var result=f.receive(incoming([0,2,3][i%3],1.,0,true))
		if result=="ROCKED":
			count+=1
			check(not f.guard and not f.low_guard and f.rocked>=2.2 and f.rocked<=3.2,"Guard drop and duration")
			var duration=f.rocked
			f.recover(1.)
			f.tick(1.,true,true)
			check(not f.guard and not f.low_guard,"Guard lock")
			f.recover(duration)
			f.tick(.1,true)
			check(f.guard,"Guard release")
	print("ROCKS ",count," / 2000 strong counter jabs and hooks")
	check(count>140 and count<340,"Rare roll")
	for event in [incoming(1,1.,0,true),incoming(0,.60,0,true),incoming(2),incoming(3,1.,1,true),incoming(2,1.,0,true,true),incoming(6,1.,0,true)]:
		for i in 100:
			f.hp=100
			f.posture=100
			f.receive(event)
		check(f.rocked==0,"Excluded rock "+str(event))
	f.hp=1.
	f.receive(incoming(0))
	check(f.hp==1.,"Setup jab")
	f.rocked=1.
	f.receive(incoming(0))
	check(f.hp==0.,"Rocked jab finish")
	f.recover(10.)
	check(f.hp==0.,"No KO healing")

func run():
	physics_interpolation=false
	arena=load("res://Arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	var a=arena.player
	var b=arena.cpu
	for i in 7:
		reset()
		a.start(i)
		b.receive(incoming(i))
		check(is_equal_approx(100.-b.hp,[3.,6.,7.1,8.2,3.9,6.5,8.6][i]*.75),"Standing damage "+str(i))
		check(is_equal_approx(100.-a.energy,[6.,12.,11.,14.,15.,21.,28.][i]*.75),"Energy "+str(i))
	for timed in [true,false]:
		reset()
		b.last_guard=0. if timed else .4
		var outcome=b.receive(incoming(1,1.,0,false,true))
		check(outcome=="BLOCK" and is_equal_approx(b.hp,100. if timed else 99.55),"Cross block damage")
		check(is_equal_approx(b.posture,100.-4.5*(1.9 if timed else 4.1)),"Cross block posture")
	for rate in [30,60,120]:
		var short=straight(.84,0.,rate)
		var flush=straight(1.22,0.,rate)
		var cross_damage=straight(1.22,0.,rate,1)
		print("Clean 1.22m at %d Hz, jab %.2f / cross %.2f"%[rate,flush,cross_damage])
		check(cross_damage>flush*1.5,"Clean cross outdamages jab "+str(rate))
		var incoming_jab=straight(1.49,2.,rate)
		print("JAB ",rate," Hz: cramped %.2f / clean %.2f / stepping in %.2f"%[short,flush,incoming_jab])
		check(short>0 and flush>short*2. and incoming_jab>flush*1.1,"Contact quality "+str(rate))
	rock_checks()
	reset()
	a.hp=53
	b.hp=99
	arena.seconds=.01
	arena._physics_process(.02)
	check(is_equal_approx(a.hp,53.+.0022+6.6) and b.hp==100,"Corner and cap")
	var frozen=a.hp
	arena._physics_process(.1)
	check(a.hp==frozen,"No repeated healing in break")
	var e=InputEventKey.new()
	e.pressed=true
	e.keycode=KEY_ENTER
	arena._input(e)
	check(is_equal_approx(arena.baseline,a.hp-b.hp) and a.hp==frozen,"Score baseline after break")
	a.rocked=2.
	a.rock_duration=2.2
	arena.frame(.1)
	check(arena.hud.haze.visible,"Player haze")
	a.rocked=0.
	b.rocked=2.
	arena.frame(.1)
	check(not arena.hud.haze.visible,"CPU rock keeps vision clear")
	arena.queue_free()
	await process_frame
	print("BALANCE ",checks," checks, ",failures," failures")
	quit(int(failures>0))

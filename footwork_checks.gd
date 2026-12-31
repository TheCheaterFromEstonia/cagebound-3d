extends SceneTree
# Exercise the same acceleration, facing, confinement, IK and planted toes
# as live play. Positions are metres. Cadence is counted on touchdown.
var scene
var f
var b
var failures=0
var runs=0
var peak_drift=0.
var narrowest=INF
var shallowest=INF
var lowest=INF
var peak_speed=0.

func _initialize():
	run.call_deferred()

func check(ok,label):
	if not ok:
		failures+=1
		if failures<=10: push_error(label)

func reset(start):
	f.reset_exchange()
	f.energy=100
	f.breath=0.
	f.transform=Transform3D(Basis.IDENTITY,start)
	f.body.cover=0.
	f.pose(0.,0.)

func toes():
	return [b.legs[0][2].to_global(b.BALL),b.legs[1][2].to_global(b.BALL)]

func trial(rate, direction, mode):
	runs+=1
	var dt=1./rate
	var guarded=mode=="guard"
	var dir=Vector3.FORWARD.rotated(Vector3.UP,direction*PI/4.)
	var label="%s %d Hz dir %d"%[mode,rate,direction]
	reset(-dir*2.35)
	if mode=="fence": reset(dir*3.67)
	if mode=="circle":
		reset(Vector3.BACK*.91)
		scene.cpu.position=Vector3.ZERO
	var planted=toes()
	var count=0
	var first=-1
	var distance=0.
	var slide=0.
	var width=INF
	var depth=INF
	var height=INF
	var max_speed=0.
	var extra=0
	for tick in 3*rate:
		var old=b.swing_leg
		var prev=toes()
		var input=dir
		if mode=="creep": input*=.45/2.45
		if mode=="reverse":
			if tick>=rate*1.4: input=dir.rotated(Vector3.UP,PI/2)
			elif tick>=rate*.72: input=-dir
		if mode=="circle":
			input=f.basis*dir*(1 if tick<rate else -1)
		if tick>=2*rate: input=Vector3.ZERO
		f.tick(dt,guarded)
		var start=f.position
		scene.advance(f,input,dt)
		if mode=="circle": scene.face_opponent(dt)
		f.pose(dt,start.distance_to(f.position)/dt)
		if tick==0: check(start.distance_to(f.position)>0,label+" delayed input")
		if tick==rate and mode in ["free","guard"]:
			check(absf(f.travel.length()-(1.34 if guarded else 2.45))<.001,label+" cruise speed")
		if tick>=2*rate+ceili(rate*.10): check(f.travel.length()<.001,label+" release")
		if first<0: first=b.swing_leg
		var now=toes()
		if old>=0 and b.swing_leg!=old:
			if tick<2*rate:
				count+=1
				distance+=now[old].distance_to(planted[old])
			planted[old]=now[old]
		if tick>rate*2.66 and b.swing_leg>=0: extra+=1
		for i in 2:
			if i!=b.swing_leg:
				slide=maxf(slide,now[i].distance_to(planted[i]))
				check(absf(now[i].y)<.003,label+" floating toe")
			max_speed=maxf(max_speed,prev[i].distance_to(now[i])/dt)
		var span=b.legs[1][2].position-b.legs[0][2].position
		width=minf(width,span.x)
		depth=minf(depth,span.z)
		height=minf(height,b.hips.position.y)
	peak_drift=maxf(peak_drift,slide)
	narrowest=minf(narrowest,width)
	shallowest=minf(shallowest,depth)
	lowest=minf(lowest,height)
	peak_speed=maxf(peak_speed,max_speed)
	check(slide<.003,label+" drift %.4f"%slide)
	check(width>.12 and depth>.12,label+" stance %.3f x %.3f"%[width,depth])
	check(height>.69,label+" hip dip %.3f"%height)
	check(max_speed<8.5,label+" swing %.2f"%max_speed)
	check(extra==0,label+" extra steps")
	if mode in ["guard","free","creep"]:
		check(count>=3 and count<=({"guard":12,"free":20,"creep":7}[mode]),label+" cadence %d"%count)
		if direction%2==0:
			check(first==(0 if direction in [0,2] else 1),label+" wrong opening foot")
		if rate==60 and direction==0:
			print(mode," 2s / steps ",count," mean %.3f m"%(distance/maxi(count,1)))

func taps(rate):
	reset(Vector3.ZERO)
	for tick in rate:
		f.tick(1./rate,tick>rate*.5)
		scene.advance(f,Vector3.LEFT if tick==0 else Vector3.ZERO,1./rate)
		f.pose(1./rate,f.travel.length())
		check(b.swing_leg<0,"tiny tap triggered a shuffle")

func moving_strike(rate,id,direction):
	var dt=1./rate
	var dir=Vector3.FORWARD.rotated(Vector3.UP,direction*PI/4.)
	var label="%s %d Hz dir %d"%[f.LABELS[id],rate,direction]
	reset(-dir*1.25)
	var old=toes()
	var low=1.
	var drift=0.
	var support=1-f.limb_index(id)
	var pivot=null
	for tick in 2*rate:
		f.tick(dt,false)
		if tick==floori(.4*rate):
			f.opponent_distance=1.15
			check(f.start(id),label+" failed to start")
		var pos=f.position
		scene.advance(f,dir if tick<rate else Vector3.ZERO,dt)
		f.pose(dt,f.position.distance_to(pos)/dt)
		var now=toes()
		low=minf(low,b.hips.position.y)
		if id<4:
			var span=b.legs[1][2].position-b.legs[0][2].position
			check(span.x>.11 and span.z>.11,label+" stance")
			drift=maxf(drift,minf(old[0].distance_to(now[0]),old[1].distance_to(now[1])))
		elif f.attack==id and f.elapsed>=.32*f.MOVES[id][3]:
			if pivot==null: pivot=now[support]
			drift=maxf(drift,pivot.distance_to(now[support]))
		old=now
	check(low>.69,label+" hip dip %.3f"%low)
	check(drift<.003,label+" planted foot drift %.4f"%drift)
	check(f.attack==-1,label+" failed recovery")

func hook_plant(rate,id):
	reset(Vector3.ZERO)
	var dt=1./rate
	f.opponent_distance=1.1
	f.start(id)
	var initial=toes()
	for tick in rate:
		f.tick(dt,false)
		scene.advance(f,Vector3.FORWARD,dt)
		f.pose(dt,f.travel.length())
		var now=toes()
		check(now[1].distance_to(initial[1])<.003,"hook dragged rear foot")
		if f.hook_progress>=1.:
			check(absf(now[0].y)<.003 and now[0].z<initial[0].z-.1,"hook missed plant at active frame")
			return
	check(false,"missing hook step")

func run():
	physics_interpolation=false
	scene=load("res://Arena.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	f=scene.player
	b=f.body
	for rate in [30,60,120]:
		taps(rate)
		for id in [2,3]: hook_plant(rate,id)
		for d in 8:
			for id in 7: moving_strike(rate,id,d)
			for mode in ["creep","guard","free","reverse","fence"]:
				trial(rate,d,mode)
		for d in [2,6]: trial(rate,d,"circle")
	print("%d movement trials + 168 strike entries / max drift %.5f m / min width %.3f depth %.3f hip %.3f / peak swing %.2f"%[runs,peak_drift,narrowest,shallowest,lowest,peak_speed])
	print("Footwork failures ",failures)
	scene.queue_free()
	await process_frame
	quit(int(failures>0))

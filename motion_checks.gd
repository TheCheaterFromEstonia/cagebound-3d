extends SceneTree

var failures=0
var fighter

func _initialize():
	run.call_deferred()

func check(ok,label):
	if not ok:
		failures+=1
		if failures<=10: push_error(label)

func reset():
	fighter.reset_exchange()
	fighter.transform=Transform3D.IDENTITY
	fighter.energy=100
	fighter.breath=0
	fighter.body.cover=0
	fighter.pose(0.,0.)

func hook(id,rate):
	reset()
	var b=fighter.body
	fighter.start(id)
	var chin=b.head.position.y-.065
	var previous=b.arms[fighter.limb_index(id)][2].transform*(Vector3.UP*.102)
	var top=-INF
	var bottom=INF
	var dt=1./rate
	while fighter.elapsed<fighter.MOVES[id][3]:
		fighter.tick(dt,false)
		fighter.pose(dt,0.)
		# Allow the lower resting hand to gather during startup only. It
		# must reach chin height before the hook starts its inward arc.
		if fighter.elapsed<.065:
			check(b.striking_point.distance_to(previous)<dt*6.,"hook gather jumped")
			previous=b.striking_point
			continue
		var h=b.striking_point.y
		top=maxf(top,h)
		bottom=minf(bottom,h)
		if fighter.elapsed<=.10: check(absf(h-chin)<.045,"hook must load at chin")
	print("%d Hz hook %d chin %.3f glove %.3f..%.3f"%[rate,id,chin,bottom,top])
	check(top-bottom<.055 and chin-bottom<.05,"rising hook")

func kick(id,rate,hit):
	reset()
	var b=fighter.body
	var dt=1./rate
	var apex=fighter.MOVES[id][3]
	var foot=b.legs[1-fighter.limb_index(id)][2]
	var anchor=null
	var drift=0.
	var covered=false
	fighter.start(id)
	while fighter.attack>=0:
		fighter.tick(dt,true)
		if fighter.attack<0: break
		if hit and fighter.elapsed>=apex and not fighter.landed:
			fighter.landed=true
			fighter.stopped_at=fighter.elapsed
		var since=fighter.elapsed-apex
		if since>0 and since<.18: fighter.rotate_y(.5*dt)
		fighter.pose(dt,0)
		if fighter.elapsed>=apex*.65 and since<.17:
			var ball=foot.to_global(b.BALL)
			if anchor==null: anchor=ball
			drift=maxf(drift,ball.distance_to(anchor))
			check(absf(ball.y)<.003,"floating support toe")
		if fighter.guard:
			check(since>=.159 and fighter.phase==fighter.Phase.RECOVER,"premature kick guard")
			covered=true
			check(not fighter.start(0),"attack cancelled recovery")
			check(not fighter.low_guard,"low cover during replant")
	print("%d Hz kick %d hit=%s drift %.4f cover=%s"%[rate,id,hit,drift,covered])
	check(drift<.005,"pivot drift")
	check(covered==(hit or id!=6),"incorrect replant defense")

func turning(rate):
	reset()
	var b=fighter.body
	var dt=1./rate
	var worst=0.
	var steps=[false,false]
	fighter.start(1)
	for i in rate:
		var old=[b.legs[0][2].to_global(b.BALL),b.legs[1][2].to_global(b.BALL)]
		fighter.tick(dt,false)
		fighter.rotate_y(.68*dt)
		fighter.pose(dt,0)
		if b.swing_leg>=0: steps[b.swing_leg]=true
		var drift=INF
		for j in 2:
			drift=minf(drift,old[j].distance_to(b.legs[j][2].to_global(b.BALL)))
		worst=maxf(worst,drift)
	print("%d Hz turn drift %.4f steps %s"%[rate,worst,steps])
	check(steps==[true,true] and worst<.006,"turn lost both plants")

func moving_combo(rate,speed):
	reset()
	var b=fighter.body
	var dt=1./rate
	var peak=0.
	var slide=0.
	var links=0
	fighter.start(0)
	for frame in rate:
		var old=[b.legs[0][2].to_global(b.BALL),b.legs[1][2].to_global(b.BALL)]
		var id=fighter.attack
		if id in [0,1] and fighter.can_buffer(id+1): fighter.request(id+1)
		fighter.tick(dt,false)
		if fighter.attack<0: break
		if id!=fighter.attack: links+=1
		fighter.position+=Vector3.FORWARD*speed*dt
		fighter.rotate_y(.32*dt)
		fighter.pose(dt,speed)
		var drift=INF
		for j in 2:
			var foot=b.legs[j][2].to_global(b.BALL)
			var delta=old[j].distance_to(foot)
			drift=minf(drift,delta)
			peak=maxf(peak,delta/dt)
		slide=maxf(slide,drift)
	print("%d Hz moving combo %.2f m/s peak %.3f m/s slide %.4f links %d"%[rate,speed,peak,slide,links])
	check(links==2 and slide<.008 and peak<7.,"moving combo foot continuity")

func run():
	fighter=load("res://fighter.gd").new()
	root.add_child(fighter)
	check(fighter.build(true),"rig and motion GLB")
	var b=fighter.body
	for section in 5:
		var offset=b.transfer.position_track_interpolate(b.hip_track,float(section))-Vector3.UP*.89
		check(offset.length()<.001,"hip seam")
		check(b.transfer.rotation_track_interpolate(b.spine_track,float(section)).angle_to(Quaternion.IDENTITY)<.001,"spine seam")
	check(b.transfer.position_track_interpolate(b.hip_track,1./6).distance_to(Vector3(-.02,.856,-.01))<.001,"GLB axis and time")
	for rate in [30,60,120]:
		for id in [2,3]: hook(id,rate)
		for id in [4,5,6]:
			for hit in [true,false]: kick(id,rate,hit)
		turning(rate)
		for speed in [.92,1.52]: moving_combo(rate,speed)
	fighter.free()
	print("Motion failures ",failures)
	quit(int(failures>0))

extends SceneTree
var scene
var failed=0
# Observe dispatch without requiring audio hardware.
class CueLog:
	extends "res://fight_audio.gd"
	var impacts=0
	func cue(event: String, strength: float=1., pan: float=0.) -> void:
		if event in ["punch","hook","body","block"]: impacts+=1


func _initialize():
	run.call_deferred()

func check(ok,label):
	if not ok:
		failed+=1
		if failed<12: push_error(label)

func joints(b):
	var points=[b.head.position,b.chest.position]
	for side in 2:
		for chain in [b.arms[side],b.legs[side]]:
			for part in chain: points.append(part.position)
	return points

func press(id):
	if id in [2,3]:
		var key=InputEventKey.new()
		key.keycode=KEY_Q if id==2 else KEY_E
		key.pressed=true
		scene._input(key)
	else:
		var click=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT if id==0 else MOUSE_BUTTON_RIGHT
		click.pressed=true
		scene._input(click)

func trial(rate,mode,seq,late=false):
	scene.corners()
	scene.cpu.hp=100
	scene.audio.impacts=0
	var f=scene.player
	var other=scene.cpu
	var dt=1./rate
	f.position=Vector3.ZERO
	var dist=1.8 if mode=="miss" else 1.02
	other.position=Vector3.FORWARD*dist
	scene.face_opponent(1)
	f.opponent_distance=dist
	other.guard=mode=="block"
	other.pose(0,0)
	f.pose(0,0)
	var neutral=joints(f.body)
	var previous=neutral
	var frames=[]
	var starts=[0]
	var index=0
	var events=0
	var closest=100.
	var jump=0.
	var slide=0.
	var apex=0.
	var reload=-10.
	var ball=Vector3(0,.178,-.044)
	var anchor=f.body.legs[0][2].to_global(ball)
	var contact_count=0
	var cost=0.
	for id in seq: cost+=f.MOVES[id][2]
	var tag="%d %s %s"%[rate,mode,seq]+(" late" if late else "")
	press(seq[0])
	f.tick(0.,false)
	check(f.attack==seq[0],tag+" opener")
	for frame in rate*3:
		if index+1<seq.size() and f.pending<0 and (not late or f.elapsed>=f.link_time(seq[index+1])+.035):
			press(seq[index+1])
		var elapsed=f.elapsed
		f.tick(dt,false)
		if f.attack<0:
			break
		if f.elapsed<elapsed:
			contact_count=0
			index+=1
			starts.append(frame)
			check(f.attack==seq[index],tag+" order")
		f.pose(dt,0)
		var event=f.sample_contact(other,dt)
		f.stop_at_surface(other,event)
		if not event.is_empty():
			f.landed=true
			events+=1
			contact_count+=1
			scene.contact(f,other,event)
			check(contact_count==1,tag+" duplicate")
			check(event.blocked==(mode=="block"),tag+" guard")
		var points=joints(f.body)
		for j in [2,5,8,11]:
			var now=(points[j+1]-points[j]).slide(points[j].direction_to(points[j+2]))
			var old=(previous[j+1]-previous[j]).slide(previous[j].direction_to(previous[j+2]))
			check(now.dot(old)>-.015,tag+" pole flip")
		check(f.body.max_error<.0001,tag+" segment length")
		if index==0: apex=minf(apex,points[4].z)
		if index==1 and f.elapsed<.105: reload=maxf(reload,points[4].z-apex)
		var delta=0.
		var sample=[]
		for j in points.size():
			sample.append([points[j].x,points[j].y,points[j].z])
			delta=maxf(delta,points[j].distance_to(neutral[j]))
			if index>0 and f.elapsed<.15:
				jump=maxf(jump,points[j].distance_to(previous[j])*rate)
		if index>0 and f.elapsed<.15:
			closest=minf(closest,delta)
			slide=maxf(slide,anchor.distance_to(f.body.legs[0][2].to_global(ball)))
		frames.append(sample)
		previous=points
		check(is_equal_approx(f.energy,100.-cost) or index+1<seq.size(),tag+" stamina")
	check(events==(0 if mode=="miss" else seq.size()) and events==scene.history.size(),tag+" event count")
	check(scene.audio.impacts==events,tag+" audio dispatch")
	check(starts.size()==seq.size(),tag+" incomplete")
	check(closest>.07 and slide<.020 and jump<13,tag+" link constraints")
	check(previous[4].distance_to(neutral[4])<.055 and previous[10].distance_to(neutral[10])<.055,tag+" guard recovery")
	if seq==[0,0]: check(absf(reload-.14)<.02,tag+" reload")
	if seq==[0,0]: print("Pump ",tag," ",snappedf(reload,.001))
	print(tag," starts ",starts," events ",events," nearest %.3f speed %.2f foot %.2f"%[closest,jump,slide])
	if not late and seq[0]==0 and rate==60 and mode=="hit" and "trace" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://board/private"))
		var path="res://board/private/after"+str(seq.size())+".json"
		var file=FileAccess.open(path,FileAccess.WRITE)
		file.store_string(JSON.stringify({"starts":starts,"frames":frames,"neutral":frames[0]}))

# Follow the same rear arm from a standing right click or a buffered one-two.
func cross_trial(rate,distance,linked=false,guard=false,low=false):
	scene.corners()
	scene.audio.impacts=0
	var a=scene.player
	var b=scene.cpu
	a.hp=100
	b.hp=100
	a.position=Vector3.ZERO
	b.position=Vector3.FORWARD*distance
	scene.face_opponent(1)
	a.opponent_distance=distance
	a.pose(0.,0.)
	var dt=1./rate
	for i in int(rate*.2):
		b.tick(dt,guard,low)
		b.pose(dt,0.)
	var tag="%d Hz cross %.2f linked=%s guard=%s low=%s"%[rate,distance,linked,guard,low]
	if low: a.request(1,true)
	else: press(0 if linked else 1)
	var rear_ball=a.body.legs[1][2].to_global(a.body.BALL)
	var crosses=0
	var previous_angle=0.
	var peak=0.
	for i in rate:
		if a.attack==0 and a.can_buffer(1): press(1)
		a.tick(dt,false)
		b.tick(dt,guard,low)
		scene.advance(b,Vector3.ZERO,dt)
		a.pose(dt,0.)
		b.pose(dt,0.)
		var e=a.sample_contact(b,dt)
		a.stop_at_surface(b,e)
		if a.attack==1 and not a.landed and not low:
			if not linked and not guard and distance==1.30:
				var pivot=a.body.legs[1][2].to_global(a.body.BALL)
				check(pivot.distance_to(rear_ball)<.003,tag+" rear forefoot drift")
				if not e.is_empty():
					var hip=rad_to_deg(a.body.hips.rotation.y)
					var shoulder_yaw=rad_to_deg(a.body.chest.rotation.y)
					print(tag," hip %.1f shoulders %.1f impact %.3f"%[hip,shoulder_yaw,a.elapsed])
					check(hip>39. and hip<48. and shoulder_yaw>57. and shoulder_yaw<67.,tag+" turn")
					check(a.elapsed<=.18+dt,tag+" delivery")
			var arm=a.body.arms[1]
			var shoulder=arm[0].position
			var elbow=arm[1].position
			var wrist=arm[2].position
			var angle=rad_to_deg((shoulder-elbow).angle_to(wrist-elbow))
			peak=maxf(peak,wrist.y-shoulder.y)
			if not e.is_empty() and not guard:
				print(tag," angle %.1f rise %.3f forearm %.3f"%[angle,peak,wrist.y-elbow.y])
				check(peak<.12 and absf(wrist.y-elbow.y)<.105,tag+" punch line")
				check(angle>=previous_angle and angle>=(128 if linked else 145) and angle<176,tag+" extension")
			previous_angle=maxf(previous_angle,angle)
		if e.is_empty(): continue
		a.landed=true
		scene.contact(a,b,e)
		if e.move==1:
			crosses+=1
			check(e.blocked==guard and (e.zone!=0)==low,tag+" target")
	var expected=0 if distance>=1.6 else 1
	check(crosses==expected and scene.audio.impacts==expected+int(linked),tag+" event count")
	for i in 2:
		check(absf(a.body.torso.get_blend_shape_value(i))<.001,tag+" shoulder recovery")

func boundaries():
	var f=scene.player
	for reason in ["guard","energy","stun","cap"]:
		scene.corners()
		f.start(0)
		f.request(1)
		check(f.pending==-1,"Too early")
		f.elapsed=.17
		f.landed=true
		f.phase=f.Phase.RECOVER
		if reason=="cap": f.chain=3
		f.request(1)
		if reason=="energy": f.energy=1
		if reason=="stun":
			f.receive({"move":1,"power":1.,"blocked":false,"counter":false,"zone":0})
		for i in 8: f.tick(1./60,reason=="guard")
		check(f.attack==0,"Invalid cancel "+reason)
	for dist in [1.02,1.18]:
		scene.corners()
		var cpu=scene.cpu
		cpu.position=f.position+Vector3.RIGHT*dist
		scene.face_opponent(1)
		scene.brain.blitz_timer=2.
		cpu.start(0)
		for i in 20:
			var ai=scene.brain.decide(1./60,cpu,f)
			cpu.request(ai.strike,ai.low)
			cpu.tick(1./60,false)
			cpu.pose(1./60,0)
			cpu.stop_at_surface(f,{})
			if cpu.chain==2: break
		check(cpu.chain==2 and cpu.attack==(0 if dist>1.10 else 1),"CPU entry at %s"%dist)

func run():
	physics_interpolation=false
	scene=load("res://Arena.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.audio=CueLog.new()
	scene.add_child(scene.audio)
	scene.banner=""
	for code in [KEY_J,KEY_K]:
		var key=InputEventKey.new()
		key.keycode=code
		key.physical_keycode=code
		key.pressed=true
		scene._input(key)
		check(scene.player.pending==-1,"Standing keyboard straight")
	press(1)
	check(scene.player.pending==1,"Right click cross")
	for rate in [30,60,120]:
		cross_trial(rate,1.30)
		cross_trial(rate,1.20,true)
		cross_trial(rate,1.20,false,true)
		cross_trial(rate,1.10,false,false,true)
		cross_trial(rate,1.10,false,true,true)
		cross_trial(rate,1.65)
		for mode in ["hit","block","miss"]:
			for seq in [[0,1,2],[0,0],[2,1,2],[3,2,1]]:
				trial(rate,mode,seq)
				trial(rate,mode,seq,true)
	boundaries()
	scene.queue_free()
	await process_frame
	print("Combo failures ",failed)
	quit(int(failed>0))

extends SceneTree

var arena
var failures=0

class CueLog:
	extends "res://fight_audio.gd"
	var impacts=[]
	func cue(event: String, strength: float=1., _pan: float=0.) -> void:
		if event in ["punch","body","block"]:
			impacts.append([event,strength])

func _initialize():
	run.call_deferred()

func check(ok,label):
	if not ok:
		failures+=1
		push_error(label)

func trial(rate,distance,guard,body=false):
	var a=arena.player
	var b=arena.cpu
	arena.corners()
	arena.audio.impacts.clear()
	a.hp=100
	b.hp=100
	a.breath=0.
	b.breath=1.7
	a.position=Vector3.ZERO
	b.position=Vector3.FORWARD*distance
	arena.face_opponent(1)
	a.opponent_distance=distance
	a.pose(0.,0.)
	b.pose(0.,0.)
	var dt=1./rate
	var tag="%d Hz %.2f %s %s"%[rate,distance,guard,"body" if body else "head"]
	for i in int(rate*.25):
		b.tick(dt,guard!="open",guard=="low")
		b.pose(dt,0.)
	var lead=b.body.arms[0][2].to_global(Vector3.UP*.102)
	var rear=b.body.arms[1][2].to_global(Vector3.UP*.102)
	var head=b.body.head.global_position
	if guard=="open":
		check(lead.y<head.y-.15 and rear.y>lead.y+.04 and rear.y<head.y-.075,tag+" resting hands")
	elif guard=="high":
		check(minf(lead.y,rear.y)>head.y-.065,tag+" high guard")
	var peak=0.
	var contact_gap=0.
	var count=0
	var max_angle=0.
	var long_jab=distance==1.363 and guard=="open" and not body
	var blocked=guard==("low" if body else "high")
	a.start(0,body)
	for i in rate:
		a.tick(dt,false)
		b.tick(dt,guard!="open",guard=="low")
		a.pose(dt,0.)
		b.pose(dt,0.)
		peak=maxf(peak,b.body.head_spring.length())
		if a.attack<0: continue
		var e=a.sample_contact(b,dt)
		a.stop_at_surface(b,e)
		if long_jab and not a.landed:
			var arm=a.body.arms[0]
			var shoulder=arm[0].position
			var elbow=arm[1].position
			var wrist=arm[2].position
			var angle=rad_to_deg((shoulder-elbow).angle_to(wrist-elbow))
			# The hand travels out first. Don't lift it above the punch line
			# with the elbow still folded, or re-bend before the impact.
			if a.elapsed>=.065 and a.elapsed<=.12:
				check(wrist.y-shoulder.y<.075,tag+" early hand lift")
			if not e.is_empty():
				print(tag," max prior ",max_angle," contact ",angle," wrist rise ",wrist.y-shoulder.y)
				check(angle>=max_angle and angle>155 and angle<176,tag+" elbow timing")
				check(absf(wrist.y-shoulder.y)<.115 and absf(wrist.y-elbow.y)<.08,tag+" punch line")
			max_angle=maxf(max_angle,angle)
		if e.is_empty(): continue
		count+=1
		a.landed=true
		contact_gap=b.body.head.global_position.distance_to(a.probes()[0])
		check(e.blocked==blocked and (e.zone!=0)==body,tag+" target")
		arena.contact(a,b,e)
	var n=0 if distance>=1.7 else 1
	var cues=arena.audio.impacts
	check(count==n and cues.size()==n and arena.history.size()==n,tag+" single event, closest gap "+str(a.min_gap))
	check(absf(a.body.torso.get_blend_shape_value(0))<.001,tag+" shoulder recovery")
	check(b.body.head_spring.length()<.001,tag+" settle")
	if n==0 or cues.is_empty(): return [0.,0.]
	check(cues[0][0]==("block" if blocked else ("body" if body else "punch")),tag+" cue")
	if blocked or body:
		check(peak==0.,tag+" false snap")
	if not body and distance>1.:
		check(contact_gap>.28 if blocked else absf(contact_gap-.181)<.012,tag+" impact gap "+str(contact_gap))
	return [peak,cues[0][1]]

func run():
	physics_interpolation=false
	arena=load("res://Arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	arena.audio=CueLog.new()
	arena.add_child(arena.audio)
	for rate in [30,60,120]:
		var soft=trial(rate,.90,"open")
		var clean=trial(rate,1.21,"open")
		var block=trial(rate,1.21,"high")
		trial(rate,1.21,"low")
		trial(rate,1.36,"open")
		trial(rate,1.363,"open")
		trial(rate,1.7,"open")
		trial(rate,1.1,"low",true)
		trial(rate,1.1,"high",true)
		check(absf(clean[0]-.26)<.04 and clean[0]>soft[0]*2., "clean snap")
		check(clean[1]>.9 and clean[1]>maxf(soft[1],block[1])*2.,"cue separation")
		print(rate," Hz peak radians ",clean[0]," cue strengths ",[soft[1],clean[1],block[1]])
	arena.queue_free()
	await process_frame
	print("Jab failures ",failures)
	quit(int(failures>0))

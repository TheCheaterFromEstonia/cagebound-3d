extends RefCounted

enum { STANDING, SHOT, DOWN, RISING }
const POSITIONS=["CLOSED GUARD","HALF GUARD","SIDE CONTROL","MOUNT"]
const SHOT_POSE=preload("res://takedown.gd")
const POSE=preload("res://ground_pose.gd")
var state=STANDING
var stage=0
var top=1 # Player is +1, CPU is -1.
var winner=0
var finish=""
var blend=0.0
var view_angle=0.0
var cooldown=0.0
var shot_wait=0.0
var cpu_wait=0.0
var time=0.0
var cursor=0.0
var center=.56
var width=.14
var sub=0
var progress=0.
var striker=0
var heavy=false
var swing=0.
var hit=false
var flinch=0.
var notice=""
var notice_time=0.
var anchor=Vector3.ZERO
var heading=Basis.IDENTITY
var origins=[]
var poses=[]
var transition=0.
var rise_from=0.
var stuffed=false
var seated=false

func reset():
	state=STANDING
	winner=0
	finish=""
	blend=0.
	sub=0
	progress=0.
	striker=0
	flinch=0.
	cooldown=0.
	shot_wait=randf_range(12,18)
	notice_time=0.
	poses.clear()
	origins.clear()

func active():
	return state!=STANDING

func show_note(label):
	notice=label
	notice_time=.85

func fighter(a,side):
	return a.player if side==1 else a.cpu

func save_pose(a):
	origins=[a.player.transform,a.cpu.transform]
	poses=[a.player.body._capture_pose(),a.cpu.body._capture_pose()]
	transition=0.

func shoot(a,side):
	var attacker=fighter(a,side)
	var defender=fighter(a,-side)
	if cooldown>0 or attacker.attack>=0 or attacker.stun>0:
		return
	if attacker.energy<24 or attacker.position.distance_to(defender.position)>1.72:
		if side==1: show_note("TAKEDOWN  /  CLOSE DISTANCE" if attacker.energy>=24 else "LOW STAMINA")
		return
	if defender.attack>=0 and defender.phase==defender.Phase.ACTIVE:
		if side==1: show_note("SHOT INTERRUPTED")
		cooldown=.5
		return
	save_pose(a)
	top=side
	state=SHOT
	seated=false
	stage=0
	view_angle=a.angle
	heading=Basis.looking_at(defender.position.direction_to(attacker.position),Vector3.UP)
	anchor=(defender.position+heading.z*.19).limit_length(2.94)
	attacker.energy-=24
	a.brain.end_blitz()
	for f in [attacker,defender]:
		f.reset_exchange()
		f.momentum=Vector3.ZERO
		f.body.recoil=Vector2.ZERO
		f.body.velocity=Vector2.ZERO
	time=0.
	cursor=0.
	center=.55
	width=.17
	notice_time=0.
	shot_wait=randf_range(15,26)

func rise(a):
	stuffed=state==SHOT
	if stuffed: anchor=((a.player.position+a.cpu.position)*.5).limit_length(2.94)
	save_pose(a)
	rise_from=blend
	state=RISING
	time=0.
	striker=0
	sub=0

func handle(a,key):
	if state==STANDING:
		if key!=KEY_T: return false
		shoot(a,1)
		return true
	if cooldown>0 or state==RISING: return true
	var timed=absf(cursor-center)<=width
	if state==SHOT:
		if show_sprawl_meter() and key==KEY_T:
			if timed and a.player.energy>=8:
				a.player.energy-=8
				show_note("SPRAWL")
				rise(a)
			else:
				cooldown=.36
		return true
	if sub!=0:
		if key==KEY_G:
			cooldown=.37
			if timed:
				progress+=24 if sub==1 else -26
				center=.74 if cursor<.5 else .26
			else:
				progress-=10*sub
			check_sub(a)
		return true
	if striker!=0 or transition<1: return true
	if key in [KEY_J,KEY_K]:
		punch(a,1,key==KEY_K)
	elif key==KEY_G and can_submit(1):
		submit(1)
	elif key in [KEY_T,KEY_Q,KEY_E]:
		if stage==3 and top==1: return true
		cooldown=.36
		if timed and a.player.energy>=6:
			a.player.energy-=6
			pass_guard(a,1)
		else:
			show_note("MISSED WINDOW" if not timed else "LOW STAMINA")
	return true

func can_submit(side):
	return (side==top and stage>=1) or (side!=top and stage==0)

func submit(side):
	sub=side
	progress=18 if sub==1 else 28
	cooldown=.18
	cpu_wait=1.2

func check_sub(a):
	if progress>=100:
		winner=sub
		finish="SUBMISSION"
	elif progress<=0:
		sub=0
		cooldown=.4
		cpu_wait=1.
		show_note("SUBMISSION ESCAPED")
		a.audio.cue("cheer",.5)

func pass_guard(a,side):
	if side!=top and stage==0:
		show_note("BACK TO FEET")
		rise(a)
		return
	save_pose(a)
	stage=clampi(stage+(1 if side==top else -1),0,3)
	center=.3 if center>.5 else .7
	cpu_wait=1.5

func punch(a,side,power):
	var f=fighter(a,side)
	var cost=(11 if power else 6)*f.STAMINA_SCALE
	if f.energy<cost: return
	f.energy-=cost
	f.guard=false
	if side==1: a.cpu.guard=a.cpu.rocked<=0 and a.brain.rng.randf()<.23
	striker=side
	heavy=power
	swing=0.
	hit=false

func resolve_punch(a):
	var target=fighter(a,-striker)
	var source=fighter(a,striker)
	var arm=source.body.arms[int(heavy)]
	var knuckle=arm[2].to_global(Vector3.UP*.102)
	if knuckle.distance_to(target.body.head.global_position)>.209:
		a.audio.cue("swing",.45)
		return
	var covered=target.guard
	var damage=source.DAMAGE_SCALE*(8.0 if heavy else 4.)*(1+stage*.18 if striker==top else .56)
	if covered:
		damage*=.15
	target.hp=maxf(0,target.hp-damage)
	a.audio.cue("block" if covered else "punch",damage/10.)
	if not covered:
		flinch=.2
		target.body.mark_face(target.body.head.to_local(knuckle).x,damage)
	if target.hp<=0:
		winner=striker
		finish="TKO"

func step(a,dt):
	cooldown=maxf(0,cooldown-dt)
	notice_time=maxf(0,notice_time-dt)
	if state==STANDING:
		shot_wait-=dt
		if shot_wait<=0 and a.cpu.energy>=45 and a.brain.blitz_timer<=0 and a.player.attack<0:
			shoot(a,-1)
		if not active(): return false
	time+=dt
	if state==SHOT:
		var duration=SHOT_POSE.WINDOW
		cursor=minf(1,time/duration)
		blend=smoothstep(.22,SHOT_POSE.FINISH,time)
		if not seated:
			SHOT_POSE.entry(a,self,minf(time,SHOT_POSE.SEATED))
			if top==1 and time>=.55*duration and time-dt<.55*duration and a.cpu.energy>32 and a.brain.rng.randf()<.18:
				show_note("SHOT DEFENDED")
				rise(a)
				return true
			if time<SHOT_POSE.SEATED: return true
			save_pose(a)
			seated=true
			heading*=Basis(Vector3.UP,SHOT_POSE.TURN)
			a.audio.cue("mat",.9)
			a.venue.crowd.react(.45)
		transition=smoothstep(SHOT_POSE.SEATED,SHOT_POSE.FINISH,time)
		if time>=SHOT_POSE.FINISH:
			state=DOWN
			time=0.
			width=.14
			cpu_wait=1.65
	elif state==RISING:
		transition=smoothstep(0,.63,time)
		blend=rise_from*(1.-transition)
		POSE.stand(a,self)
		if transition>=1:
			state=STANDING
			cooldown=.65
			for f in [a.player,a.cpu]:
				f.reset_exchange()
				f.pose(0,0)
		return true
	else:
		transition=minf(1,transition+dt/.36)
		a.player.guard=a.player.rocked<=0 and Input.is_key_pressed(KEY_SHIFT) and striker!=1 and sub==0
		if striker==0: a.cpu.guard=false
		cursor=pingpong(time*1.12,1.)
		flinch=maxf(0,flinch-dt)
		for f in [a.player,a.cpu]:
			f.energy=minf(100,f.energy+dt*(3. if striker!=0 else 8.))
		cpu_wait-=dt
		if sub!=0:
			progress+=dt*(-8 if sub==1 else 14)
			check_sub(a)
		elif striker!=0:
			swing=minf(1.,swing+dt/(.65 if heavy else .45))
		elif cpu_wait<=0 and transition>=1:
			cpu_wait=a.brain.rng.randf_range(1.05,1.9)
			var roll=a.brain.rng.randf()
			if roll<.18 and can_submit(-1):
				submit(-1)
			elif roll<.52 and (top==1 or stage<3):
				pass_guard(a,-1)
				if state==RISING: return true
			else:
				punch(a,-1,roll>.75)
	POSE.down(a,self)
	if striker!=0:
		if not hit and swing>=.5:
			hit=true
			resolve_punch(a)
		if swing>=1: striker=0
	return true

func show_sprawl_meter():
	return state==SHOT and top==-1 and cursor<=center+width

func prompt():
	if state==SHOT: return "T   SPRAWL IN GREEN" if show_sprawl_meter() else "TAKEDOWN"
	if state==RISING: return "RETURNING TO STANCE"
	if sub!=0: return ("FINISH" if sub==1 else "ESCAPE")+"   /   G IN GREEN   ·   %d%%"%int(progress)
	var action="T  PASS" if top==1 else "T  ESCAPE"
	if top==1 and stage==3: action="HOLD MOUNT"
	return POSITIONS[stage]+("  ·  TOP     " if top==1 else "  ·  BOTTOM     ")+action+"     J / K  STRIKE     SHIFT  COVER"+("     G  SUB" if can_submit(1) else "")

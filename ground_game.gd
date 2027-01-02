extends RefCounted

enum { STANDING, SHOT, DOWN, RISING }
enum { GUARD, HALF, SIDE, MOUNT, TURTLE, BACK }
const POSITIONS=["CLOSED GUARD","HALF GUARD","SIDE CONTROL","MOUNT","TURTLE","BACK CONTROL"]
const EXIT=-1
const POST=-2
# Each link specifies the technique, destination, stamina cost and reversal.
const TOP_LINKS=[
	{KEY_W:["Open guard",HALF,10],KEY_A:["Stack pass",SIDE,17]},
	{KEY_W:["Knee cut",SIDE,10],KEY_A:["Knee slide",MOUNT,16]},
	{KEY_W:["Step over",MOUNT,11],KEY_A:["Take back",BACK,16]},
	{KEY_W:["Take back",BACK,13],KEY_A:["Side control",SIDE,7]},
	{KEY_W:["Take back",BACK,11],KEY_A:["Spin to side",SIDE,10]},
	{KEY_W:["Roll to mount",MOUNT,13],KEY_A:["Follow to knees",TURTLE,8]}
]
const BOTTOM_LINKS=[
	{KEY_W:["Hip bump",MOUNT,18,true],KEY_A:["Scissor sweep",MOUNT,15,true],KEY_D:["Break posture",POST,6]},
	{KEY_W:["Knee shield",GUARD,9],KEY_A:["Underhook sweep",HALF,16,true],KEY_D:["Turn to knees",TURTLE,9]},
	{KEY_W:["Hip escape",GUARD,13],KEY_A:["Turn to knees",TURTLE,9],KEY_D:["Recover half",HALF,9]},
	{KEY_W:["Elbow escape",HALF,13],KEY_A:["Trap and roll",GUARD,19,true],KEY_D:["Turn to knees",TURTLE,10]},
	{KEY_W:["Roll to guard",GUARD,10],KEY_A:["Sit-out reversal",SIDE,17,true],KEY_D:["Recover half",HALF,12]},
	{KEY_W:["Strip hooks",TURTLE,11],KEY_A:["Turn into guard",GUARD,18,true],KEY_D:["Hip escape",HALF,16]}
]
const DIRECTIONS=[KEY_W,KEY_A,KEY_D,KEY_S]
const LETTERS={KEY_W:"W",KEY_A:"A",KEY_D:"D",KEY_S:"S"}
var attempt=0
var direction=0
var elapsed=0.
var window=0.
var technique=""
var move_duration=.72
var moving=0.
var previous=0
var reverse=false
var edge=0.
var raised=false
var posture_amount=0.
var deny_at=-1.
var denied=false
var last_cpu_key=0
var last_player_key=0
var idle=0.
var initiative=0.
var strike_queue=-1
var last_hinges={}
var pose_dt=0.
var flinch_side=0

func clear_actions():
	lock_amount=0.
	lock_target=0.
	lock_result=0
	sub_wait=0.
	finish_hold=""
	attempt=0
	moving=0.
	edge=0.
	technique=""
	raised=false
	posture_amount=0.
	idle=0.
	initiative=0.
	last_cpu_key=0
	previous=-1
	last_player_key=0
	strike_queue=-1
	last_hinges.clear()
	flinch_side=0
	reverse=false

func links(side):
	var result=(TOP_LINKS if side==top else BOTTOM_LINKS)[stage].duplicate()
	if side!=top and stage==GUARD and not raised:
		result[KEY_D]=["Arm drag",BACK,19,true]
	if side==top and stage<=MOUNT:
		result[KEY_D]=["Settle" if raised else "Posture up",POST,4]
	if side==top or stage in [GUARD,HALF,TURTLE]:
		result[KEY_S]=["Stand up",EXIT,4 if side==top else 13]
	return result

func start_move(a,side,key):
	if state!=DOWN or attempt!=0 or moving>0 or sub!=0 or striker!=0: return
	var options=links(side)
	if not options.has(key):
		if side==1 and key==KEY_S: show_note("CLEAR THE PIN FIRST")
		return
	var spec=options[key]
	var f=fighter(a,side)
	if f.energy<spec[2]:
		if side==1: show_note("LOW STAMINA")
		return
	f.energy-=spec[2]
	f.guard=false
	attempt=side
	direction=key
	technique=spec[0]
	elapsed=0.
	idle=0.
	denied=false
	deny_at=-1.
	var opponent=fighter(a,-side)
	var advantage=clampf((f.energy-opponent.energy)*.004+initiative*side,-.26,.26)
	window=.60-advantage*.48
	if side==1:
		var chance=.25-advantage+(.23 if last_player_key==key else 0.)
		if key==KEY_S and top==1: chance=0.
		if a.brain.rng.randf()<clampf(chance,0.,.78): deny_at=window*.64
		last_player_key=key
	else:
		last_cpu_key=key
	notice_time=0.

func deny(a,side,key):
	if attempt!=-side or denied: return
	denied=true
	var f=fighter(a,side)
	if key!=direction or f.energy<7 or f.rocked>0:
		if side==1: show_note("WRONG DIRECTION" if key!=direction else "CAN'T DENY")
		return
	f.energy-=7
	edge=0.
	attempt=0
	cooldown=.16
	cpu_wait=.95 if side==1 else .26
	initiative=.25*side
	show_note("DENIED  /  "+technique.to_upper() if side==1 else "COUNTERED  /  CHANGE DIRECTION")

func commit_move(a):
	var side=attempt
	var spec=links(side)[direction]
	attempt=0
	edge=0.
	cpu_wait=a.brain.rng.randf_range(.8,1.35)
	initiative=0.
	if spec[1]==EXIT:
		show_note("BACK TO FEET")
		rise(a)
		return
	if spec[1]==POST:
		raised=side==top and not raised
		initiative=side*.16
		show_note("POSTURED UP" if raised else "LOW POSTURE")
		return
	save_pose(a)
	previous=stage
	stage=spec[1]
	reverse=spec.size()>3 and spec[3]
	if reverse:
		top=-top
		anchor=((a.player.position+a.cpu.position)*.5).limit_length(2.94)
	if stage==BACK and reverse: heading*=Basis(Vector3.UP,PI)
	if (stage==TURTLE) != (previous==TURTLE) and BACK not in [previous,stage]:
		heading*=Basis(Vector3.UP,PI)
	raised=false
	move_duration=.99 if reverse else (.84 if stage in [MOUNT,BACK] else .74)
	if BACK in [stage,previous] or TURTLE in [stage,previous]: move_duration=1.09
	if previous==GUARD and stage==BACK: move_duration=1.38
	moving=move_duration
	a.venue.crowd.react(.55 if reverse else .23)

func choose_cpu(a):
	var cpu=a.cpu
	cpu_wait=a.brain.rng.randf_range(.88,1.58)
	if cpu.energy<12: return
	var roll=a.brain.rng.randf()
	var on_top=top==-1
	if can_submit(-1) and cpu.energy>=22 and roll<(.32 if stage==BACK else .16):
		submit(a,-1)
		return
	if on_top and roll<(.69 if stage in [MOUNT,SIDE,BACK] or raised else .38):
		punch(a,-1,cpu.energy>21 and (raised or a.player.hp<24 or roll>.28))
		return
	if not on_top and stage in [GUARD,HALF] and roll>.82:
		punch(a,-1,false)
		return
	var choices=[]
	var options=links(-1)
	for key in DIRECTIONS:
		if not options.has(key) or options[key][2]>cpu.energy: continue
		var weight=2
		if key==KEY_S: weight=1 if on_top else 6
		if key==KEY_W: weight=4
		if key==KEY_D and on_top: weight=0 if raised else 3
		if key==last_cpu_key: weight=mini(weight,1)
		if options[key][1]==previous: weight=mini(weight,1)
		for j in weight: choices.append(key)
	if not choices.is_empty():
		start_move(a,-1,choices[a.brain.rng.randi_range(0,choices.size()-1)])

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
	clear_actions()
	state=STANDING
	winner=0
	finish=""
	blend=0.
	sub=0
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
	clear_actions()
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
	clear_actions()
	stuffed=state==SHOT
	if not stuffed and stage in [BACK,TURTLE]: heading*=Basis(Vector3.UP,PI)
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
		grapple_input(a,key)
		return true
	if attempt!=0:
		if attempt==-1 and key in DIRECTIONS: deny(a,1,key)
		return true
	if moving>0: return true
	if striker!=0:
		if striker==1 and swing>.70 and key in [KEY_J,KEY_K]:
			strike_queue=int(key==KEY_K)
		return true
	if key in [KEY_J,KEY_K]:
		punch(a,1,key==KEY_K)
	elif key==KEY_G and can_submit(1):
		if a.player.energy<16:
			show_note("LOW STAMINA")
		else:
			submit(a,1)
	else:
		var action={KEY_T:KEY_S if top==-1 and stage==GUARD else KEY_W,KEY_Q:KEY_A,KEY_E:KEY_D}.get(key,key)
		start_move(a,1,action)
	return true

# Ordered exchanges for the attacker and defender. Each command changes
# the hold. A missed input yields one exchange, not an instant finish.
const HOLDS={
	GUARD:["TRIANGLE",["Isolate arm","Cut angle","Lock legs"],["Posture up","Frame","Clear knee"],[KEY_A,KEY_D,KEY_W]],
	HALF:["KIMURA",["Control wrist","Figure four","Rotate"],["Clasp hands","Free elbow","Retract arm"],[KEY_D,KEY_W,KEY_A]],
	SIDE:["KIMURA",["Control wrist","Figure four","Rotate"],["Clasp hands","Free elbow","Retract arm"],[KEY_D,KEY_W,KEY_A]],
	MOUNT:["ARM TRIANGLE",["Pin arm","Trap shoulder","Settle"],["Frame","Make space","Free arm"],[KEY_W,KEY_A,KEY_D]],
	BACK:["REAR NAKED CHOKE",["Seatbelt","Clear hands","Lock grip"],["Fight hands","Peel wrist","Clear neck"],[KEY_A,KEY_W,KEY_D]]
}
var lock_time=0.
var lock_step=0
var lock_target=0.
var lock_amount=0.
var lock_delay=0.
var lock_round=0
var lock_result=0
var lock_window=0.
var sub_wait=0.
var finish_hold=""

func can_submit(side):
	return state==DOWN and stage in HOLDS and ((side==top) != (stage==GUARD)) and sub_wait<=0

func submit(a,side):
	if not can_submit(side) or fighter(a,side).energy<16 or striker!=0 or moving>0 or attempt!=0 or sub!=0: return
	idle=0.
	raised=false
	fighter(a,side).energy-=12
	a.cpu.guard=false
	a.player.guard=false
	sub=side
	lock_step=0
	lock_round=0
	lock_target=.36
	lock_result=0
	notice_time=0.
	lock_delay=.37
	reset_lock_window(a)
	cpu_wait=1.2

func reset_lock_window(a):
	var balance=clampf((a.player.energy-a.cpu.energy)*.003,-.2,.2)
	lock_window=1.36+balance-.075*lock_step
	lock_time=lock_window

func command():
	var keys=HOLDS[stage][3]
	var step=clampi(lock_step,0,2)
	return keys[step] if sub==1 else keys[2-step]

func grapple_input(a,key):
	if lock_delay>0 or lock_result!=0 or key not in DIRECTIONS: return
	lock_exchange(a,key==command())

func lock_exchange(a,correct):
	var won=correct if sub==1 else not correct
	lock_round+=1
	lock_step+=1 if won else -1
	fighter(a,sub if won else -sub).energy=maxf(0.,fighter(a,sub if won else -sub).energy-3.)
	lock_delay=.34
	if lock_step>=3:
		lock_target=1.
		lock_result=1
		lock_delay=.5
	elif lock_step<0 or lock_round>=7:
		lock_target=0.
		lock_result=-1
	else:
		lock_target=.36+.285*lock_step
		reset_lock_window(a)

func step_lock(a,dt):
	lock_amount=move_toward(lock_amount,lock_target,dt*2.7)
	if lock_delay>0:
		lock_delay=maxf(0.,lock_delay-dt)
		if lock_delay>0: return
	if lock_result==1:
		winner=sub
		finish="SUBMISSION"
		finish_hold=HOLDS[stage][0]
		a.venue.crowd.react(.88)
	elif lock_result==-1:
		initiative=-sub*.24
		sub=0
		lock_amount=0.
		cooldown=.14
		cpu_wait=.95
		sub_wait=3.
		idle=0.
		show_note("SUBMISSION ESCAPED")
		a.audio.cue("cheer",.5)
	else:
		lock_time-=dt
		if lock_time<=0: lock_exchange(a,false)

func hold_prompt():
	if lock_result!=0: return "LOCKED" if lock_result==1 else "ESCAPING"
	var action=HOLDS[stage][1 if sub==1 else 2][lock_step]
	return ("FINISH" if sub==1 else "DEFEND")+"   /   "+LETTERS[command()]+"   "+action.to_upper()

func punch(a,side,power):
	var f=fighter(a,side)
	var cost=(11 if power else 6)*f.STAMINA_SCALE
	if f.energy<cost:
		if side==1: show_note("LOW STAMINA")
		return
	if side!=top and stage in [TURTLE,BACK]:
		if side==1: show_note("FACE YOUR OPPONENT FIRST")
		return
	idle=0.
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
	var damage=source.DAMAGE_SCALE*(8.0 if heavy else 4.)*([.84,1.,1.12,1.26,.94,.9][stage]*(1.+.27*posture_amount) if striker==top else .56)
	if covered:
		damage*=.15
	target.hp=maxf(0,target.hp-damage)
	a.audio.cue("block" if covered else "punch",damage/10.)
	if not covered:
		flinch=.2
		flinch_side=-striker
		initiative=striker*.16
		target.body.mark_face(target.body.head.to_local(knuckle).x,damage)
	if target.hp<=0:
		winner=striker
		finish="TKO"

func step(a,dt):
	pose_dt=dt
	cooldown=maxf(0,cooldown-dt)
	sub_wait=maxf(0.,sub_wait-dt)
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
		idle+=dt
		flinch=maxf(0,flinch-dt)
		initiative=move_toward(initiative,0.,dt*.08)
		posture_amount=move_toward(posture_amount,float(raised),dt*3.6)
		a.player.guard=a.player.rocked<=0 and Input.is_key_pressed(KEY_SHIFT) and striker!=1 and sub==0 and attempt!=1 and moving<=0
		if striker==0: a.cpu.guard=false
		cursor=pingpong(time*1.12,1.)
		for side in [1,-1]:
			var f=fighter(a,side)
			if side!=striker and side!=attempt and moving<=0 and sub==0:
				f.energy=minf(100,f.energy+dt*(4. if f.guard else 8.))
		if moving>0:
			moving=maxf(0.,moving-dt)
			transition=smoothstep(0.,1.,1.-moving/move_duration)
			if moving<=0:
				if reverse: show_note("REVERSAL")
				reverse=false
		elif attempt!=0:
			elapsed+=dt
			edge=sin(PI*clampf(elapsed/window,0.,1.))
			if attempt==1 and deny_at>=0 and elapsed>=deny_at and not denied:
				deny(a,-1,direction)
			if attempt!=0 and elapsed>=window:
				commit_move(a)
				if state==RISING: return true
		elif sub!=0:
			step_lock(a,dt)
		elif striker!=0:
			if striker==1: cpu_wait-=dt
			swing=minf(1.,swing+dt/(.65 if heavy else .45))
		elif idle>9.:
			show_note("REFEREE STAND-UP")
			rise(a)
			return true
		else:
			cpu_wait-=dt
			if cpu_wait<=0: choose_cpu(a)
	POSE.down(a,self)
	if striker!=0:
		if not hit and swing>=.5:
			hit=true
			resolve_punch(a)
		if swing>=1:
			striker=0
			if strike_queue>=0 and cpu_wait<=0:
				strike_queue=-1
				choose_cpu(a)
			elif strike_queue>=0:
				var power=strike_queue==1
				strike_queue=-1
				punch(a,1,power)
	return true

func show_sprawl_meter():
	return state==SHOT and top==-1 and cursor<=center+width

func prompt():
	if state==SHOT: return "T   SPRAWL IN GREEN" if show_sprawl_meter() else "TAKEDOWN"
	if state==RISING: return "RETURNING TO STANCE"
	if sub!=0: return HOLDS[stage][0]+"    /    "+str(clampi(lock_step+1,1,3))+" OF 3"
	if attempt==-1: return ("TOO LATE" if denied else LETTERS[direction]+"   DENY")+"   /   "+technique.to_upper()
	if attempt==1 or moving>0: return technique.to_upper()
	return POSITIONS[stage]+("   /   TOP" if top==1 else "   /   BOTTOM")+("   /   POSTURED" if raised else "")

func controls():
	var list=PackedStringArray()
	var options=links(1)
	for key in DIRECTIONS:
		if options.has(key): list.append(LETTERS[key]+"  "+options[key][0])
	if can_submit(1): list.append("G  "+HOLDS[stage][0].capitalize())
	return "     ".join(list)

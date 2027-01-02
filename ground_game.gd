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
var brace_amount=0.
var posture_amount=0.
var deny_at=-1.
const COUNTER_SECONDS=1.5
const SETTLE_SECONDS=3.6
const ENTRY_SECONDS=4.5
var misses=0
var next_try=0.
var decisions=0
var guard_blend=[0.,0.]
var last_punch=-1
var shot_exposed=false
var last_cpu_key=0
var last_player_key=0
var idle=0.
var initiative=0.
var strike_queue=-1
var punch_duration=.5
var punch_power=1.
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
	brace_amount=0.
	posture_amount=0.
	idle=0.
	initiative=0.
	last_cpu_key=0
	decisions=0
	guard_blend=[0.,0.]
	last_punch=-1
	misses=0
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
		if (side==1 or online) and key==KEY_S: show_note("CLEAR THE PIN FIRST")
		return
	var spec=options[key]
	var f=fighter(a,side)
	if f.energy<spec[2]:
		if side==1 or online: show_note("LOW STAMINA")
		return
	f.energy-=spec[2]*(1.-f.guard_bonus)
	f.guard=false
	attempt=side
	direction=key
	technique=spec[0]
	elapsed=0.
	idle=0.
	misses=0
	next_try=0.
	deny_at=-1.
	window=.85 if online else COUNTER_SECONDS if side==-1 else .59
	if side==1:
		if reads(a.cpu,key): deny_at=.39
		last_player_key=key
	else:
		last_cpu_key=key
		last_player_key=0
	notice_time=0.

# Show the same read on the HUD that the CPU will use at commitment.
# A clean strike, successful denial or change in direction beats the read.
func reads(cpu,key):
	return not online and key==last_player_key and key!=0 and not (key==KEY_S and top==1) and initiative<=.05 and cpu.energy>=7 and cpu.rocked<=0

func deny(a,side,key):
	if attempt!=-side: return
	if online or side==1:
		if elapsed<next_try or misses>=2: return
		if key!=direction:
			misses+=1
			next_try=elapsed+.18
			return
	var f=fighter(a,side)
	f.energy=maxf(0.,f.energy-7.*(1.-f.guard_bonus))
	edge=0.
	attempt=0
	cpu_wait=SETTLE_SECONDS
	initiative=.25*side
	show_note("STOPPED  /  "+technique.to_upper() if online or side==1 else "READ  /  CHANGE DIRECTION")

func commit_move(a):
	var side=attempt
	var spec=links(side)[direction]
	attempt=0
	edge=0.
	cpu_wait=SETTLE_SECONDS
	initiative=0.
	if spec[1]==EXIT:
		show_note("BACK TO FEET")
		rise(a)
		return
	if spec[1]==POST:
		raised=side==top and not raised
		initiative=side*.16
		if raised and side==-1: cpu_wait=.66
		show_note("POSTURING UP" if raised else "LOW POSTURE")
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

# Only decide after a quiet interval. Prefer an exit under pressure,
# advance from safe positions and reserve holds for established control.
func choose_cpu(a):
	var cpu=a.cpu
	cpu_wait=SETTLE_SECONDS
	if cpu.energy<14 or cpu.rocked>0: return
	var on_top=top==-1
	var options=links(-1)
	decisions+=1
	if can_submit(-1) and cpu.energy>=30 and decisions>=2 and (style==5 or stage==BACK or (decisions%3==0 and a.player.guard)):
		submit(a,-1)
		return
	if on_top and stage<=MOUNT and not a.player.guard:
		if can_punch(-1):
			punch(a,-1,cpu.energy>=24 and (decisions%2==0 or a.player.hp<30))
			cpu_wait=.52 if decisions%3!=0 else SETTLE_SECONDS
			return
		if not raised and (stage in [SIDE,MOUNT] or decisions%2==0):
			start_move(a,-1,KEY_D)
			return
	var order=[KEY_W,KEY_A,KEY_D]
	if not on_top:
		if stage==GUARD and (raised or a.player.guard): order=[KEY_D,KEY_S,KEY_W,KEY_A]
		elif options.has(KEY_S): order=[KEY_S,KEY_W,KEY_A,KEY_D]
		elif a.player.energy<40: order=[KEY_A,KEY_W,KEY_D]
	elif stage in [GUARD,HALF] and a.player.guard and not raised:
		order=[KEY_D,KEY_W,KEY_A]
	var best=0
	var score=-100
	for i in order.size():
		var key=order[i]
		if not options.has(key) or options[key][2]>cpu.energy: continue
		var value=-i
		if key==last_cpu_key: value-=3
		if options[key][1]==previous and previous>=0: value-=2
		if value>score:
			best=key
			score=value
	if best!=0: start_move(a,-1,best)

const SHOT_POSE=preload("res://takedown.gd")
const POSE=preload("res://ground_pose.gd")
var online=false
var viewer=1
var state=STANDING
var stage=0
var top=1 # Player is +1, CPU is -1.
var winner=0
var finish=""
var blend=0.0
var view_angle=0.0
var cooldown=0.0
var style=-1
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
	shot_wait=16.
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
	var shot_cost=24.*(1.-attacker.shot_bonus)
	if attacker.energy<shot_cost or attacker.position.distance_to(defender.position)>1.72:
		if side==1 or online: show_note("TAKEDOWN  /  CLOSE DISTANCE" if attacker.energy>=shot_cost else "LOW STAMINA")
		return
	if defender.attack>=0 and defender.phase==defender.Phase.ACTIVE:
		if side==1 or online: show_note("SHOT INTERRUPTED")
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
	# A tired, long shot against a fresh, settled opponent is telegraphed.
	shot_exposed=attacker.energy<40 and defender.energy>60 and defender.rocked<=0 and defender.attack<0 and attacker.position.distance_to(defender.position)>1.45
	attacker.energy-=shot_cost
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
	shot_wait=[32.,33.,14.,26.,22.,15.][style] if style>=0 else 22.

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

func handle(a,key,side=1,delay=0.):
	if state==STANDING:
		if key!=KEY_T: return false
		shoot(a,side)
		return true
	if state==RISING or (state==SHOT and cooldown>0): return true
	if state==SHOT:
		# Allow a bounded amount of transit time on the guest's sprawl cue.
		var at_input=cursor-delay/SHOT_POSE.WINDOW
		var timed=at_input>=center-width and at_input<=center+width
		if top==-side and at_input<=center+width and key==KEY_T:
			if timed and fighter(a,side).energy>=8:
				fighter(a,side).energy-=8
				show_note("SPRAWL")
				rise(a)
			else:
				cooldown=.36
		return true
	if sub!=0:
		if online:
			if lock_delay<=0 and lock_result==0 and key in DIRECTIONS:
				# First correct input wins the exchange. A wrong key concedes it.
				var victor=side if key==command(side) else -side
				lock_exchange(a,victor==1)
		else: grapple_input(a,key)
		return true
	if attempt!=0:
		if attempt==-side:
			var counter={KEY_Q:KEY_A,KEY_E:KEY_D}.get(key,key)
			if counter in DIRECTIONS: deny(a,side,counter)
		return true
	if moving>0: return true
	if striker!=0:
		if striker==side and postured(side) and swing>.60 and key in [KEY_J,KEY_K]:
			strike_queue=int(key==KEY_K)
		return true
	if key in [KEY_J,KEY_K]:
		punch(a,side,key==KEY_K)
	elif key==KEY_G and can_submit(side):
		if fighter(a,side).energy<16:
			show_note("LOW STAMINA")
		else:
			submit(a,side)
	else:
		var action={KEY_T:KEY_S if top==-side and stage==GUARD else KEY_W,KEY_Q:KEY_A,KEY_E:KEY_D}.get(key,key)
		start_move(a,side,action)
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
var buffered_key=0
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
	buffered_key=0
	lock_delay=.37
	reset_lock_window(a)
	cpu_wait=1.2

func reset_lock_window(a):
	var balance=clampf((a.player.energy-a.cpu.energy)*.003,-.2,.2)
	lock_window=1.65 if sub==-1 else 1.36+balance-.075*lock_step
	if online: lock_window=1.5
	lock_time=lock_window

func command(side=viewer):
	var keys=HOLDS[stage][3]
	var step=clampi(lock_step,0,2)
	return keys[step] if sub==side else keys[2-step]

func grapple_input(a,key):
	if lock_result!=0 or key not in DIRECTIONS: return
	if lock_delay>0:
		if buffered_key==0: buffered_key=key
		return
	lock_exchange(a,key==command())

func lock_exchange(a,host_won):
	var won=host_won if sub==1 else not host_won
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
		if buffered_key!=0:
			var code=buffered_key
			buffered_key=0
			lock_exchange(a,code==command())
			return
	if lock_result==1:
		winner=sub
		finish="SUBMISSION"
		finish_hold=HOLDS[stage][0]
		a.venue.crowd.react(.88)
	elif lock_result==-1:
		initiative=-sub*.24
		sub=0
		lock_amount=0.
		cpu_wait=SETTLE_SECONDS
		sub_wait=3.
		idle=0.
		show_note("SUBMISSION ESCAPED")
		a.audio.cue("cheer",.5)
	else:
		lock_time-=dt
		if lock_time<=0: lock_exchange(a,online and sub==-1)

func hold_prompt():
	if lock_result!=0: return "LOCKED" if lock_result==1 else "ESCAPING"
	var action=HOLDS[stage][1 if sub==viewer else 2][lock_step]
	return ("Finish   /   " if sub==viewer else "Escape   /   ")+action

func postured(side):
	return state==DOWN and side==top and stage<=MOUNT and raised and posture_amount>=.999 and winner==0

func can_punch(side):
	return postured(side) and attempt==0 and moving<=0 and sub==0 and striker==0

func punch(a,side,power):
	if not can_punch(side):
		if (side==1 or online) and state==DOWN:
			if side!=top: show_note("REVERSE TO GET ON TOP")
			elif stage>MOUNT: show_note("MOVE TO SIDE CONTROL OR MOUNT")
			else: show_note("D   /   POSTURE UP FIRST" if not raised else "SETTING POSTURE")
		return
	var f=fighter(a,side)
	var cost=(13 if power else 8)*f.STAMINA_SCALE
	if f.energy<cost:
		if side==1 or online: show_note("LOW STAMINA")
		return
	# Sample energy once so the pose clock and damage agree through contact.
	var tired=1.-smoothstep(10.,66.,f.energy)
	punch_duration=(.705 if power else .51)*(1.+.58*tired)
	if not online and side==-1: punch_duration+=.14
	punch_power=1.-.38*tired
	f.energy-=cost
	f.guard=false
	if not online and side==1:
		a.cpu.guard=a.cpu.rocked<=0 and a.cpu.energy>=7 and last_punch==int(power) and idle<2.
		last_punch=int(power)
	idle=0.
	striker=side
	heavy=power
	swing=0.
	hit=false

func resolve_punch(a):
	if not postured(striker): return
	var target=fighter(a,-striker)
	var source=fighter(a,striker)
	var arm=source.body.arms[int(heavy)]
	var knuckle=arm[2].to_global(Vector3.UP*.102)
	if knuckle.distance_to(target.body.head.global_position)>.209:
		a.audio.cue("swing",.45)
		return
	var covered=target.guard
	var damage=source.DAMAGE_SCALE*(11. if heavy else 5.4)*[.84,1.,1.12,1.26][stage]*punch_power*(1.+source.punch_bonus)
	if covered:
		damage*=.15
	target.hp=maxf(0,target.hp-damage)
	a.audio.cue("block" if covered else "punch",damage/10.)
	if not covered:
		flinch=(.20 if heavy else .12)*punch_power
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
		if not online and shot_wait<=0 and a.cpu.energy>=45 and a.brain.blitz_timer<=0 and a.player.attack<0:
			shoot(a,-1)
		if not active(): return false
	time+=dt
	if state==SHOT:
		var duration=SHOT_POSE.WINDOW
		cursor=minf(1,time/duration)
		blend=smoothstep(.22,SHOT_POSE.FINISH,time)
		if not seated:
			SHOT_POSE.entry(a,self,minf(time,SHOT_POSE.SEATED))
			if not online and top==1 and time>=.55*duration and time-dt<.55*duration and shot_exposed:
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
			cpu_wait=ENTRY_SECONDS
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
		var bracing=stage<=MOUNT and moving<=0 and sub==0 and (attempt==0 or direction==KEY_D and top==attempt)
		brace_amount=move_toward(brace_amount,float(bracing),dt*3.6)
		var lifting=raised and posture_amount<1.
		posture_amount=move_toward(posture_amount,float(raised),dt*3.6)
		if lifting and posture_amount==1.: notice_time=0.
		a.player.guard=a.player.rocked<=0 and Input.is_key_pressed(KEY_SHIFT) and striker!=1 and sub==0 and attempt!=1 and moving<=0
		if online:
			a.cpu.guard=a.cpu.rocked<=0 and bool(a.session.held&16) and striker!=-1 and sub==0 and attempt!=-1 and moving<=0
		elif striker==0: a.cpu.guard=false
		for i in 2:
			var covering=a.player.guard if i==0 else a.cpu.guard
			guard_blend[i]=move_toward(guard_blend[i],float(covering),dt*4.8)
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
			if attempt==1 and deny_at>=0 and elapsed>=deny_at:
				deny(a,-1,direction)
			if attempt!=0 and elapsed>=window:
				commit_move(a)
				if state==RISING: return true
		elif sub!=0:
			step_lock(a,dt)
		elif striker!=0:
			if striker==1: cpu_wait-=dt
			if not postured(striker):
				striker=0
				strike_queue=-1
			else:
				swing=minf(1.,swing+dt/punch_duration)
		elif idle>12.:
			show_note("REFEREE STAND-UP")
			rise(a)
			return true
		else:
			cpu_wait-=dt
			if not online and cpu_wait<=0: choose_cpu(a)
	POSE.down(a,self)
	if striker!=0:
		if not hit and swing>=.5:
			hit=true
			resolve_punch(a)
		if winner!=0:
			strike_queue=-1
		elif swing>=1:
			var previous_striker=striker
			striker=0
			if not online and strike_queue>=0 and cpu_wait<=0:
				strike_queue=-1
				choose_cpu(a)
			elif strike_queue>=0:
				var power=strike_queue==1
				strike_queue=-1
				punch(a,previous_striker,power)
	return true

func show_sprawl_meter():
	return state==SHOT and top==-viewer and cursor<=center+width

func prompt():
	if state==SHOT: return "T   SPRAWL IN GREEN" if show_sprawl_meter() else "TAKEDOWN"
	if state==RISING: return "RETURNING TO STANCE"
	if sub!=0: return HOLDS[stage][0]+"    /    "+str(clampi(lock_step+1,1,3))+" OF 3"
	if attempt==-1: return technique.to_upper()
	if attempt==1 or moving>0: return technique.to_upper()
	return POSITIONS[stage]+("   /   TOP" if top==viewer else "   /   BOTTOM")+("   /   POSTURED" if postured(top) else "")

func action_label(code,actions,detail):
	if code==KEY_G: return HOLDS[stage][0].capitalize() if detail else "Submit"
	var spec=actions[code]
	if detail or spec[1]<0: return spec[0]
	if spec.size()>3:
		if spec[1]==BACK: return "Take back"
		if stage==GUARD: return "Hip bump" if code==KEY_W else "Scissor"
		return "Reverse"
	return ["Guard","Half guard","Side","Mount","Turtle","Take back"][spec[1]]

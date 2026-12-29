extends Node3D
# Each profile is [damage, total seconds, energy, extension time, AI range in metres].
# Contact is always resolved against moving body volumes.
const HEAD_KICK = 6
const MOVES = [
	[3.0,.41,6.0,.17,1.26], [5.6,.59,12.0,.236,1.28],
	[7.1,.54,11.0,.225,1.04], [8.2,.62,14.0,.258,1.08],
	[3.9,.85,15.0,.35,1.38], [6.5,1.01,21.0,.43,1.52],
	[8.6,1.16,28.0,.49,1.27]]
const LABELS = ["JAB","CROSS","LEAD HOOK","REAR HOOK","TEEP","ROUNDHOUSE","HEAD KICK"]
enum Phase { IDLE, LOAD, ACTIVE, RECOVER }
var phase := Phase.IDLE
var stamina_bonus := 0.0
var momentum := Vector3.ZERO
var hp := 100.0
var energy := 100.0
var posture := 100.0
var stun := 0.0
var guard := false
var attack := -1
var elapsed := 0.0
var kick_contact_time := -1.0
var landed := false:
	set(value):
		if not value:
			kick_contact_time=-1.0
		elif not landed and attack==HEAD_KICK:
			kick_contact_time=elapsed
		landed=value
var travel := Vector3.ZERO
var move_speed := 0.0
var sweep_from := []
var peak_speed := 0.0
var min_gap := INF
const MIN_PROBE_SPEED = .48
var ragdoll = preload("res://ko_fall.gd").new()
const HURT_RADII = [.121,.186,.157]
const ACTIVE_START = .49
const ACTIVE_END = 1.13
var body = preload("res://fighter_art.gd").new()
var team: Color
var breath := 0.0
var low := false
var low_guard := false
var whiff := false
var speed_scale := 1.0
var force := 1.0
var last_guard := 0.0
var last_impact := 0.0
var prev := []
var last_targets := []
var pending := -1
const BUFFER_SECONDS := .1
const HOOK_STEP_METRES := .12
var hook_stride := 0.0
var hook_progress := 0.0
var hook_committed := false
var queue_timer := 0.0
var pending_low := false
var chain := 0
var last_side := -1
var chain_time := 0.0
var interrupt := false
var opponent_distance := 1.4

func build(red):
	add_child(body)
	if not body.build(red):
		return false
	team = Color("ed2339" if red else "1f88ff")
	breath = 1.7 if red else 0.0
	return true

func reset_exchange():
	hook_stride=0.0
	hook_progress=0.0
	hook_committed=false
	queue_timer=0.0
	move_speed=0.0
	sweep_from=[]
	peak_speed=0.0
	min_gap=INF
	travel=Vector3.ZERO
	elapsed=0
	interrupt=false
	landed=false
	phase = Phase.IDLE
	attack = -1
	pending = -1
	stun = 0
	guard = false
	low_guard = false
	last_guard = 0
	last_impact = 0
	chain = 0
	chain_time = 0
	prev.clear()
	last_targets.clear()
	whiff = false
	body.reset_motion()

static func limb_index(i):
	return 1 if i==HEAD_KICK else i%2

func request(i,body_shot=false):
	if i<0 or i>=MOVES.size():
		return
	if attack>=0:
		var remaining = MOVES[attack][1]-elapsed
		if attack==HEAD_KICK and kick_contact_time>=0:
			remaining=kick_contact_time+.48-elapsed
		if landed and not interrupt and chain<3 and attack<4 and i<4 and limb_index(i)!=last_side:
			remaining=minf(remaining,1.79*MOVES[attack][3]-elapsed)
		if remaining>BUFFER_SECONDS*speed_scale+.000001:
			return
	pending=i
	pending_low=body_shot
	queue_timer=BUFFER_SECONDS

func hook_step(motion: Vector3) -> Vector3:
	if attack not in [2,3] or interrupt or stun>0 or landed:
		return Vector3.ZERO
	var forward=-basis.z
	if not hook_committed:
		hook_committed=true
		if motion.dot(forward)>.3:
			hook_stride=minf(HOOK_STEP_METRES,maxf(0,opponent_distance-.79))
			travel=Vector3.ZERO
	var previous=hook_progress
	hook_progress=smoothstep(0.0,MOVES[attack][3]*ACTIVE_START,elapsed)
	return forward*hook_stride*(hook_progress-previous)

func start(i,body_shot=false):
	if i<0 or i>=MOVES.size() or attack>=0 or stun>0 or (guard and i!=HEAD_KICK) or hp<=0:
		return false
	var combo = chain_time>0 and last_side!=limb_index(i) and chain<3 and i<4
	var cost = MOVES[i][2]/(1.0+stamina_bonus)
	if energy<cost:
		return false
	chain = chain+1 if combo else 1
	chain_time=0
	last_side=limb_index(i)
	force=lerpf(.72,1.0,clampf(energy/40,0,1))
	speed_scale=(1.08 if combo else 1.0)*lerpf(.84,1.0,force)
	energy -= cost
	attack=i
	hook_stride=0.0
	hook_progress=0.0
	hook_committed=false
	low=i!=HEAD_KICK and (i>=4 or body_shot)
	guard=false
	low_guard=false
	last_guard=0.0
	landed=false
	interrupt=false
	whiff=false
	phase=Phase.LOAD
	elapsed=0
	prev=[]
	sweep_from=[]
	peak_speed=0.0
	min_gap=INF
	body.target_distance=opponent_distance
	return true

func tick(dt,blocking,defend_low=false):
	if hp<=0:
		return
	stun=maxf(0,stun-dt)
	last_impact=maxf(0,last_impact-dt)
	chain_time=maxf(0,chain_time-dt)
	whiff=false
	if attack>=0:
		elapsed+=dt*speed_scale
		var cycle = MOVES[attack][1]
		if attack==HEAD_KICK and kick_contact_time>=0:
			cycle=kick_contact_time+.48
		var u = elapsed/MOVES[attack][3]
		if not interrupt:
			if u>=ACTIVE_START and u<=ACTIVE_END and not landed:
				phase=Phase.ACTIVE
			elif (landed or u>ACTIVE_END) and phase!=Phase.RECOVER:
				whiff=not landed
				phase=Phase.RECOVER
		var link = pending>=0 and pending<4 and limb_index(pending)!=last_side and chain<3 and attack<4 and landed and not interrupt
		if elapsed+.000001>=cycle or (link and u+.000001>=1.79):
			chain_time=.23 if landed and not interrupt else 0.0
			attack=-1
			phase=Phase.IDLE
	guard=blocking and attack<0 and stun<=0 and posture>0
	low_guard=guard and defend_low
	last_guard=last_guard+dt if guard else 0.0
	if not guard and last_impact<=0:
		posture=minf(100,posture+dt*16)
	if attack<0:
		energy=minf(100,energy+dt*(8 if guard else 16))
	if pending>=0:
		queue_timer-=dt
		if start(pending,pending_low) or queue_timer<=.000001:
			pending=-1

func targets():
	return [body.head.global_position,body.chest.to_global(Vector3(0,.39,-.012)),body.chest.to_global(Vector3(0,.218,-.018))]

func probe_radius():
	return .074 if attack<4 else .06

func probes():
	if attack<0:
		return []
	var side = limb_index(attack)
	if attack<4:
		return [body.arms[side][2].to_global(Vector3(0,.102,0))]
	var limb=body.legs[side]
	var ankle=limb[2].global_position
	var knee=limb[1].global_position
	if attack==4:
		return [ankle,limb[2].to_global(Vector3(0,.125,0))]
	return [ankle.lerp(knee,.42),ankle.lerp(knee,.19),ankle,limb[2].to_global(Vector3(0,.078,0))]

# Test relative swept segments so fast fists cannot skip a moving target.
func sample_contact(other,dt):
	var points=probes()
	var zones=other.targets()
	var event={}
	var first_time=INF
	var closest=INF
	if phase==Phase.ACTIVE and not landed and prev.size()==points.size():
		for k in points.size():
			var velocity=(points[k]-prev[k])/dt
			peak_speed=maxf(peak_speed,velocity.length())
			if velocity.length()<MIN_PROBE_SPEED:
				continue
			for zone in zones.size():
				var old_center=last_targets[zone] if last_targets.size()==3 else zones[zone]
				var a=prev[k]-old_center
				var b=points[k]-zones[zone]
				var travel=b-a
				var reach = HURT_RADII[zone]+probe_radius()
				# Earliest sphere entry across ALL probe/zone pairs. If already
				# overlapping at window start, prefer the closest normalized centre.
				var d2=travel.length_squared()
				var closest_t=clampf(-a.dot(travel)/maxf(d2,.0000001),0,1)
				min_gap=minf(min_gap,(a+travel*closest_t).length()-reach)
				var outside=a.length_squared()-reach*reach
				var t=0.0
				if outside>0:
					var dot=a.dot(travel)
					var discriminant=dot*dot-d2*outside
					if d2<.0000001 or dot>=0 or discriminant<0:
						continue
					t=outside/(-dot+sqrt(discriminant))
				var distance=(a+travel*t).length()/reach
				if t>1.0 or t>first_time or (t==first_time and distance>=closest):
					continue
				first_time=t
				closest=distance
				var blocked=other.guard and ((zone==0 and not other.low_guard) or (zone!=0 and other.low_guard))
				var power=force*lerpf(.73,1.08,clampf(velocity.length()/6.8,0,1))
				if attack>=5 and k>=2:
					power*=.78 # Ankle or foot grazed before the shin arrived.
				event={"move":attack,"zone":zone,"point":prev[k].lerp(points[k],t),
					"probe":k,"speed":velocity.length(),"fraction":t,"blocked":blocked,
					"counter":other.phase==Phase.LOAD or (other.phase==Phase.RECOVER and not other.landed),
					"power":power}
	sweep_from=prev
	prev=points
	last_targets=zones
	return event

func receive(event):
	var i=event.move
	var damage=MOVES[i][0]*event.power
	if i==HEAD_KICK and event.zone!=0:
		# Crowding the high kick intercepts the shin before it reaches the jaw.
		damage*=.65
	last_impact=.65
	if event.blocked:
		var timed=last_guard<=.14
		posture=maxf(0,posture-damage*(1.9 if timed else 4.1))
		if posture>0:
			if not timed:
				hp=minf(hp,maxf(.1,hp-damage*.1))
			return "BLOCK"
		stun=.82
		guard=false
		posture=21
	else:
		damage*=1.32 if event.counter else 1.0
		if event.zone!=0:
			energy=maxf(0,energy-damage*(1.35 if i>=4 else 2.35))
			damage*=.84
		stun=clampf(damage*.028,.05,.27)
		if phase==Phase.LOAD or (phase==Phase.ACTIVE and not landed and damage>5.5):
			interrupt=true
			phase=Phase.RECOVER
			chain_time=0
			speed_scale=1.38
			body.cancel_strike()
	hp=maxf(0,hp-damage)
	if event.blocked:
		return "GUARD BREAK"
	return "COUNTER" if event.counter else LABELS[i]

func pose(dt,speed):
	breath+=dt*3.5
	if hp<=0:
		ragdoll.step(body,dt)
		return
	body.animate(self,dt,speed)

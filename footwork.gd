extends RefCounted
# World-space forefoot contacts. Only the free foot is steered. The fighter
# root follows the arena immediately, even during a sidestep or a reversal.
const BASE = [Vector3(-.174,.044,-.218),Vector3(.174,.044,.208)]
const YAW = [.07,-.53]
const MIN_WIDTH = .15
const MIN_DEPTH = .16
const MAX_SPAN = .88
const TAKEOFF = .22 # Fraction of kick extension time before the striking foot lifts.

var swing := -1
var support_shift := Vector3.ZERO
var lean := Vector3.ZERO
var weight := 0.
var roll := [0.,0.]
var drive := 0.
var tips := []
var anchors := []
var previous_root := Vector3.ZERO
var previous_yaw := 0.
var progress := 0.
var last := -1
var arc_height := 0.
var landing := Vector3.ZERO
var hook_plant := false

func _init():
	for i in 2:
		tips.append(Vector3.FORWARD.rotated(Vector3.UP,YAW[i])*.178)

func reset():
	anchors.clear()
	hook_plant=false
	swing=-1
	last=-1
	progress=0.
	weight=0.
	drive=0.
	support_shift=Vector3.ZERO
	lean=Vector3.ZERO
	roll=[0.,0.]

# Clamp the *destination* against the opposite ankle. Two independent
# tracks preserve the stagger even as the retreating leg catches up.
func constrain(point: Vector3, basis: Basis, i: int) -> Vector3:
	var side=i*2-1
	var support: Vector3=anchors[1-i]
	var diff: Vector3=(basis.inverse()*(point-support)-tips[i]+tips[1-i])*side
	diff.x=clampf(diff.x,MIN_WIDTH,.74)
	diff.z=clampf(diff.z,MIN_DEPTH,.80)
	diff.y=0.
	diff=diff.limit_length(MAX_SPAN)
	return support+basis*(diff*side+tips[i]-tips[1-i])

func choose(f, feet, travel, dt):
	var errors=[feet[0]-anchors[0],feet[1]-anchors[1]]
	var d0=errors[0].length()
	var d1=errors[1].length()
	var speed=travel.length()
	if speed<.16:
		# A stable split base is a valid stop. Don't march back to exact
		# rest coordinates after small taps, guard changes or tracking yaw.
		if maxf(d0,d1)<.165:
			var base=BASE[1]-BASE[0]+f.basis.inverse()*(errors[0]-errors[1])
			if base.x>.22 and base.z>.25 and base.length()<.765: return -1
		return 0 if d0>d1 else 1
	var dir=travel/speed
	var lag0=errors[0].dot(dir)
	var lag1=errors[1].dot(dir)
	if maxf(lag0,lag1)+speed*dt<.058 and maxf(d0,d1)<.15:
		return -1
	if absf(lag0-lag1)>.055:
		return 0 if lag0>lag1 else 1
	if last>=0 and minf(lag0,lag1)>0: return 1-last
	# Open with the lead leg going forward or left, the rear going back or right.
	var local=f.basis.inverse()*dir
	if absf(local.x+local.z)<.001: return 0 if local.x<0 else 1
	return 0 if local.x+local.z<0 else 1

func stride_time(speed: float, local: Vector3) -> float:
	var lateral=smoothstep(.70,1.,absf(local.x))
	var distance=minf(.19+.055*speed,.292-.026*lateral)
	return clampf(distance/maxf(.1,speed),.103,.30)

# A short push-off, an even swing and a soft landing. A full ease-in/out
# compresses most of a long step into just the middle few physics ticks.
func swing_fraction(t: float) -> float:
	const RAMP=.20
	if t<RAMP: return t*t/(2.*RAMP*(1.-RAMP))
	if t>1.-RAMP: return 1.-(1.-t)*(1.-t)/(2.*RAMP*(1.-RAMP))
	return (t-.5*RAMP)/(1.-RAMP)

func step(f, dt):
	var stance=BASE.duplicate()
	var feet=[f.to_global(BASE[0]+tips[0]),f.to_global(BASE[1]+tips[1])]
	# Corner placement and scripted restarts can relocate a fighter by
	# metres in one tick. Those are new plants, not strides to catch up.
	if anchors.is_empty() or dt<=0 or previous_root.distance_to(f.position)>.42:
		reset()
		anchors=feet
		previous_root=f.position
		previous_yaw=f.rotation.y
		return stance
	var travel: Vector3=(f.position-previous_root)/dt
	var turn=clampf(angle_difference(previous_yaw,f.rotation.y)/dt,-3.,3.)
	previous_root=f.position
	previous_yaw=f.rotation.y
	var motion=(f.basis.inverse()*travel).limit_length(2.45)
	lean=lean.lerp(Vector3(motion.z*.018,0.,-motion.x*.012),1.-exp(-dt*20.))
	if f.attack>=4:
		# Land the support foot first. The kicking leg pushes from its
		# actual take-off point until the weight has changed sides.
		swing=-1
		last=-1
		var kicking=f.limb_index(f.attack)
		var time=f.elapsed/f.MOVES[f.attack][3]
		var setup=smoothstep(0.,TAKEOFF,time)
		for i in 2:
			var start=f.to_local(anchors[i])-tips[i]
			if i==kicking:
				start.y=lerpf(start.y,BASE[i].y,smoothstep(0.,.10,time))
				stance[i]=start.lerp(BASE[i],smoothstep(TAKEOFF,.65,time))
			else:
				stance[i]=start.lerp(BASE[i],setup)
				stance[i].y+=.028*sin(PI*setup)
		if time>=.65: anchors[kicking]=feet[kicking]
		weight=move_toward(weight,0.,dt*10.)
		drive=move_toward(drive,0.,dt*10.)
		support_shift=support_shift.move_toward(Vector3.ZERO,dt*.7)
		roll=[0.,0.]
		return stance

	var speed=travel.length()
	drive=lerpf(drive,minf(1.,speed/1.6),1.-exp(-dt*17.))
	var duration=stride_time(speed,f.basis.inverse()*travel.normalized())
	# Land on a whole physics tick before the trailing leg runs out
	# of reach. Rounding up every stride accumulates metres of error.
	duration=maxf(dt,floorf(duration/dt+.0001)*dt)
	# When a hook steps in from a planted base, land the lead foot by
	# the opening of the hit window. Never cut short an existing stride.
	var stepping=f.attack in [2,3] and f.hook_stride>0 and not f.interrupt and not f.landed
	if swing<0:
		hook_plant=stepping and f.hook_progress<1. and f.elapsed<=dt*f.speed_scale+.00001
		swing=0 if hook_plant else choose(f,feet,travel,dt)
		if swing>=0:
			progress=0.
			arc_height=0.
			landing=anchors[swing]
	var load_side=0.
	roll[1]=0.
	if swing>=0:
		var old=progress
		if not stepping: hook_plant=false
		progress=f.hook_progress if hook_plant else minf(1.,progress+dt/duration)
		if progress>.9999: progress=1.
		var remaining=duration*(1.-progress)
		var lookahead=remaining+duration*.62
		var heading=Basis(Vector3.UP,turn*remaining)*f.basis
		var target=f.position+travel*lookahead+heading*(BASE[swing]+tips[swing])
		if hook_plant:
			heading=f.basis
			target=feet[0]-heading.z*f.hook_stride*(1.-progress)
		target=constrain(target,heading,swing)
		# Retarget from where the foot is now. Never interpolate all the
		# way from take-off again when input changes late in the stride.
		if old<.55 or hook_plant:
			landing=target
			arc_height=maxf(arc_height,clampf(anchors[swing].distance_to(landing)*.075,.012,.042))
		else:
			landing=landing.move_toward(target,dt*2.)
		var blend=1.-(1.-swing_fraction(progress))/(1.-swing_fraction(old))
		var pos=anchors[swing].move_toward(anchors[swing].lerp(landing,blend),dt*7.6)
		anchors[swing]=constrain(pos,f.basis,swing)
		var arc=sin(PI*progress)
		anchors[swing].y+=arc_height*arc*arc
		roll[swing]=arc_height*.58*arc*(1.-progress)
		load_side=(1.-2.*swing)*arc*minf(1.,arc_height/.026)
		if progress>=1.:
			roll[swing]=0.
			last=swing
			swing=-1
	for i in 2:
		stance[i]=f.to_local(anchors[i])-tips[i]
	# The hips follow the middle of the base, then load the support side.
	# Damping prevents a step or a changed landing from jolting the spine.
	weight=lerpf(weight,load_side,1.-exp(-dt*20.))
	var mid: Vector3=(stance[0]+stance[1]-BASE[0]-BASE[1])*.5
	mid.y=0.
	# Push off the rear forefoot rather than locking a straight knee
	# as the hips travel past it. Roll the heel down on the catch step.
	roll[1]+=smoothstep(.24,.45,stance[1].z)*.046*drive
	var shift=mid.limit_length(.20)*.65+Vector3(.048,0,.033)*weight
	shift.y=-.034*drive
	support_shift=support_shift.lerp(shift,1.-exp(-dt*19.))
	return stance

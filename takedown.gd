extends RefCounted

# Seconds from input. The original defence meter runs independently of the fall.
const WINDOW = .72
const SEATED = .90
const FINISH = 1.18
const TURN = .48

static func attach_head(b):
	# A rotating spine carries the neck on an arc, even during a pose blend.
	var neck = b.chest.transform * Vector3(0,.627,-.012)
	b.head.position = neck + b.head.basis * Vector3(0,.101,-.017)

static func entry(a,g,t):
	var shooter = g.fighter(a,g.top)
	var defender = g.fighter(a,-g.top)
	var pivot = g.origins[int(defender==a.cpu)].origin
	var drive = smoothstep(.49,.81,t)
	var fall = smoothstep(.64,SEATED,t)
	var lock = smoothstep(.19,.46,t)
	var drop = smoothstep(.0,.32,t)
	var contact = smoothstep(.11,.47,t)
	var angle = g.heading * Basis(Vector3.UP,TURN*drive)
	var base = pivot.lerp(g.anchor+angle.z*.08,drive)
	for f in [defender,shooter]:
		var attacking = f==shooter
		var idx = int(f==a.cpu)
		var b = f.body
		var start = g.origins[idx]
		var pose = g.poses[idx]
		var blend = smoothstep(0,.20,t) if attacking else smoothstep(.19,.47,t)
		var root = base
		var yaw = angle
		if attacking:
			yaw *= Basis(Vector3.UP,PI)
			root -= angle.z*(.652-.048*drive-.184*fall)
			root = start.origin.lerp(root,contact)
		f.transform = Transform3D(start.basis.orthonormalized().slerp(yaw,blend).scaled(start.basis.get_scale().lerp(Vector3.ONE,blend)),root)
		for i in 2: b.torso.set_blend_shape_value(i,0.)
		var height = .818-.07*lock-.16*drive-.43*fall
		var pitch = -.15-.21*lock+.21*drive+1.07*fall
		var bank = 0.
		var neck_pitch = -.10
		if attacking:
			# Drop onto the lead knee, post the other foot, then extend the hips.
			height = .825-.245*drop-.074*lock+.132*drive-.15*fall
			pitch = -.15-.53*drop-.14*lock+.12*drive-.33*fall
			bank = .51*smoothstep(.12,.38,t)-.26*fall
			neck_pitch = .32*drop-.43*fall
		b.hips.position = Vector3(0,height,0)
		b.hips.basis = Basis(Vector3.RIGHT,pitch*.45)
		b.chest.basis = Basis(Vector3.UP,bank*.25)*Basis(Vector3.BACK,bank)*Basis(Vector3.RIGHT,pitch)
		b.chest.position = b.hips.position+b.chest.basis.y*.045
		b.head.quaternion = (b.chest.basis*Basis(Vector3.RIGHT,neck_pitch)).get_rotation_quaternion()
		legs(b,attacking,t,start,pose)
		arms(b,defender.body if attacking else null,t,attacking)
		if blend<1: b._blend_pose(pose,blend,false)
		attach_head(b)
		b.lower.follow(b)
	# Resolve frames against this tick's shoulders once both torsos are placed.
	if t>=.47:
		arms(defender.body,shooter.body,t,false)

static func legs(b,attacking,t,start,pose):
	for i in 2:
		var s = i*2-1
		var hip = b.hips.transform*Vector3(.098*s,0,0)
		var saved = start*pose[8+6*i]
		var planted = b.to_local(saved.origin)
		var ankle = planted
		var axis = (b.global_basis.inverse()*saved.basis).orthonormalized()
		var pole = Vector3(.25*s,0,-1)
		if attacking:
			var lead = i==0
			var step = smoothstep(.08,.30,t) if lead else smoothstep(.39,.605,t)
			var post = Vector3(.43,.044,.10)
			# Take the deep step in world space before folding onto the knee.
			var stride = Vector3(-.09,.044,-.13)
			if lead:
				ankle = planted.lerp(stride-Vector3.BACK*(1.-smoothstep(.11,.47,t))*.42,step)
				ankle.y += .065*sin(PI*step)
				var kneel = smoothstep(.255,.417,t)
				ankle = ankle.lerp(Vector3(-.115,.182,.333),kneel)
				axis = axis.slerp(Basis(Vector3.RIGHT,-PI+.15),kneel)
				pole = Vector3(-.12,-.86*kneel,-1)
			else:
				# Roll up onto the ball before the wide recovery step.
				var roll = smoothstep(.16,.36,t)
				var toe = planted+axis*b.BALL
				axis = axis.slerp(Basis(Vector3.RIGHT,-2.62),roll)
				# Limit the trailing stride before interpolating. Clamping only
				# after the step starts makes a straight knee unlock in one tick.
				var trail = toe-axis*b.BALL
				var reach = sqrt(maxf(.01,.83*.83-pow(hip.y-trail.y,2)))
				var delta = (trail-hip).slide(Vector3.UP)
				trail += delta.limit_length(reach)-delta
				ankle = trail.lerp(post,step)
				ankle.y += .07*sin(PI*step)
				axis = axis.slerp(Basis(Vector3.UP,-.87)*Basis(Vector3.RIGHT,-PI*.5),step)
				pole = Vector3(.93,0,-.55)
			var land = smoothstep(.57,.74,t) if lead else smoothstep(.72,.90,t)
			ankle = ankle.lerp(Vector3(.31*s,.094,.37),land)
			axis = axis.slerp(Basis(Vector3.RIGHT,-4.47),land)
			pole = pole.lerp(Vector3(.47*s,-1,-1),land)
		else:
			var collect = smoothstep(.46,.79,t)
			var turn = smoothstep(.62,.90,t)
			ankle = planted.lerp(Vector3(.225*s,.15,-.40),collect)
			ankle = ankle.lerp(Vector3(.32*s,.29,-.61),turn)
			pole = pole.lerp(Vector3(.61*s,1,-.04),turn)
			axis = axis.slerp(Basis(Vector3.BACK,-.32*s)*Basis(Vector3.RIGHT,-.49),turn)
		b.solve(b.legs[i],hip,ankle,pole,.442,.41,true)
		b.legs[i][2].basis = axis

static func arms(b,other,t,attacking):
	for i in 2:
		var s = i*2-1
		var shoulder = b._shoulder(i)
		var wrist = shoulder+Vector3(.06*s,-.17,-.31)
		var pole = Vector3(s,-.72,.45)
		if attacking:
			var knee = b.to_local(other.legs[1-i][1].global_position)
			var hip = b.to_local(other.legs[1-i][0].global_position)
			# Reach around the outside first. Follow the moving thigh through
			# the turn instead of cutting straight across it to the far side.
			var curl = smoothstep(.34,.54,t)*(1.-smoothstep(.69,.85,t))
			var target = knee.lerp(hip,.22)
			var wrap = target + Vector3((.234-.093*curl)*s,0,.115-.242*curl)
			if i==1: wrap += Vector3(.002,.066,.081)*smoothstep(.26,.41,t)
			pole = Vector3(1.3*s,-.68,.8)
			wrist = wrist.lerp(wrap,smoothstep(.095,.33,t))
			var release = smoothstep(.70,.90,t)
			wrist = wrist.lerp(Vector3(.31*s,.34,-.53),release)
			wrist.x += .093*s*sin(PI*release)
		elif other:
			var back = b.to_local(other.to_global(other._shoulder(1-i)))
			wrist = wrist.lerp(back+Vector3(.065*s,.11,-.115),smoothstep(.47,.59,t))
			wrist = wrist.lerp(Vector3(.21*s,.41,.26),smoothstep(.70,.90,t))
		b.solve(b.arms[i],shoulder,wrist,pole,.315,.269)
		var glove = b.arms[i][2]
		glove.basis = b.arms[i][1].basis
		if attacking:
			# Curl the glove behind the thigh, then release for the landing.
			var grip = smoothstep(.38,.57,t)*(1.-smoothstep(.72,.89,t))
			var aim = Vector3(-s,.18,-.56).normalized()
			var arc = Quaternion(glove.basis.y,aim)
			var turn = minf(grip*.82,.90/maxf(.001,arc.get_angle()))
			glove.basis = Basis(Quaternion.IDENTITY.slerp(arc,turn))*glove.basis
			# Steer the pad clear of the bent knee, using the closest point
			# on each tapered leg segment rather than the knee pivot alone.
			var leg = other.legs[1-i]
			for j in 2:
				var p = b.to_local(leg[j].global_position)
				var q = b.to_local(leg[j+1].global_position)
				var pad = glove.position+glove.basis.y*.117
				var near = Geometry3D.get_closest_points_between_segments(glove.position,pad,p,q)
				var diff = near[0]-near[1]
				var radius = .144 if j else lerpf(.173,.147,p.distance_to(near[1])/.442)
				if diff.length()<radius:
					var direction = (pad-glove.position+diff.normalized()*(radius-diff.length())*1.44).normalized()
					glove.basis = Basis(Quaternion(glove.basis.y,direction))*glove.basis

# A timely denial pushes the defender's hips back over a widening base.
# Blend out before handing control back to the standing footwork solver.
static func sprawl(b,attacking,t,source):
	var pressure = smoothstep(0 if attacking else .066,.19,t)*(1.-smoothstep(.20,.56,t))
	if pressure<=0.: return
	var original = b._capture_pose()
	b.hips.position = Vector3(0,.50 if attacking else .65,.0 if attacking else .12)
	b.hips.basis = Basis(Vector3.RIGHT,-.49)
	b.chest.basis = Basis(Vector3.UP,.23 if attacking else 0.)*Basis(Vector3.BACK,.47 if attacking else 0.)*Basis(Vector3.RIGHT,-1.03 if attacking else -.78)
	b.chest.position = b.hips.position+b.chest.basis.y*.045
	b.head.quaternion = (b.chest.basis*Basis(Vector3.RIGHT,.29)).get_rotation_quaternion()
	for i in 2:
		var s = i*2-1
		var hip = b.hips.transform*Vector3(.098*s,0,0)
		var ankle = Vector3(.31*s,.15,.57 if i==1 else .27)
		var pole = Vector3(.6*s,0,-1)
		if attacking:
			ankle = Vector3(.23*s,.18,.34)
			pole = Vector3(.34*s,-1,-1)
		b.solve(b.legs[i],hip,ankle,pole,.442,.41,true)
		b.legs[i][2].basis = Basis(Vector3.RIGHT,-2.99 if attacking else -2.35)
		var wrist = Vector3(.28*s,.21,-.61) if attacking else Vector3(.19*s,.79,-.56)
		var elbow = Vector3(s,.36,-.45) if not attacking else Vector3(s,-.4,.4)
		b.solve(b.arms[i],b._shoulder(i),wrist,elbow,.315,.269)
		b.arms[i][2].basis = b.arms[i][1].basis
	b._blend_pose(original,pressure,false)

	if attacking and t<.24:
		# Open both elbows as the knees retreat through the grip.
		var release = smoothstep(0,.080,t)*(1.-smoothstep(.12,.24,t))
		for i in 2:
			var s = i*2-1
			var arm = b.arms[i]
			var wrist = arm[2].position+Vector3(s*.174,.07,.15)*release
			var pole = (arm[1].position-arm[0].position).normalized()
			b.solve(arm,b._shoulder(i),wrist,pole.lerp(Vector3(s,-.5,.4),release),.315,.269)
			arm[2].basis = source[5+i*6].basis.slerp(arm[1].basis,smoothstep(0,.15,t))

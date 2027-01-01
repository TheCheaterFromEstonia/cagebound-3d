extends RefCounted
const SHOT_POSE=preload("res://takedown.gd")

# The bottom fighter's hips define a stable local frame for both bodies.
static func down(a,g):
	var bottom=g.fighter(a,-g.top)
	var top=g.fighter(a,g.top)
	var offset=[Vector3(0,0,-.38),Vector3(.13,0,-.25),Vector3(.43,0,.32),Vector3(0,0,.09),Vector3(.035,0,.29),Vector3(0,0,.334)][g.stage]
	var base=g.anchor+g.heading.z*.08
	var orientation=Basis.looking_at(Vector3(0,0,.58)-offset,Vector3.UP)
	var turtle=g.stage==g.TURTLE
	var back=g.stage==g.BACK
	if turtle or back: orientation=Basis.IDENTITY
	var arc=sin(PI*g.transition) if g.moving>0 else 0.
	var bridge=g.previous==g.MOUNT and g.stage!=g.BACK
	var handoff=arc*(1. if g.reverse else 0.)
	var load_up=g.edge if g.attempt!=0 else 0.
	for f in [bottom,top]:
		var idx=int(f==a.cpu)
		var upper=f==top
		var b=f.body
		for i in 2: b.torso.set_blend_shape_value(i,0.)
		var goal=Transform3D(g.heading*orientation,base+g.heading*offset) if upper else Transform3D(g.heading,base)
		f.transform=g.origins[idx].interpolate_with(goal,g.transition)
		var breath=sin(g.time*4.)*.012
		var height=.49 if upper else .126
		var lean=-1.05 if g.stage==0 else -.82
		var pitch=-.31 if upper else PI*.5
		if upper:
			lean+=.40*g.posture_amount-.14*load_up
			if g.sub!=0: lean=-1.31
			if g.striker!=0: lean=lerpf(lean,-1.27,sin(g.swing*PI))
		else:
			lean=PI*.5+breath-.12*load_up
		if turtle:
			height=.568 if upper else .443
			lean=-.84 if upper else -1.46
			pitch=-.74
		if back:
			height=.23 if upper else .16
			lean=.04 if upper else .13
			pitch=.4
		var bank=0.
		if upper and (turtle or back):
			bank=.23 if back else -.22
			if g.striker==g.top: lean-=.39*sin(PI*g.swing)
		b.hips.position=Vector3(0,height,0)
		b.hips.basis=Basis(Vector3.RIGHT,pitch)
		b.chest.basis=Basis(Vector3.BACK,bank)*Basis(Vector3.RIGHT,lean)
		b.chest.position=b.hips.position+b.chest.basis.y*.035
		var snap=g.flinch if g.fighter(a,g.flinch_side)==f else 0.
		b.head.quaternion=(b.chest.basis*Basis(Vector3.RIGHT,(.36 if turtle else (-.17 if upper else -.12))+snap*.6)*Basis(Vector3.UP,snap*1.35)).get_rotation_quaternion()
		SHOT_POSE.attach_head(b)
		for i in 2:
			var s=i*2-1
			var hip=b.hips.transform*Vector3(.098*s,0,0)
			var ankle=Vector3(.35*s,.094,.36)
			var pole=Vector3(.51*s,-1,-1)
			if not upper:
				ankle=Vector3(.24*s,.09,-.76)
				if g.stage==0 or (g.stage==1 and i==1):
					ankle=Vector3(.056*s,.67+.023*s,-.578+.049*s) if g.stage==0 else Vector3(.29*s,.47,-.5)
				pole=Vector3(s,.58,.04) if g.stage==0 else Vector3(.68*s,1,.04)
			if turtle:
				ankle=Vector3(.40*s,.109,.29) if upper else Vector3(.20*s,.108,.37)
				pole=Vector3(.37*s,-1,-1)
			elif back:
				ankle=Vector3(.205*s,.469,-.59) if upper else Vector3(.285*s,.08,-.742)
				pole=Vector3(s,.55,0) if upper else Vector3(.24*s,1,0)
			b.solve(b.legs[i],hip,ankle,pole,.442,.41,true)
			if back:
				b.legs[i][2].basis=Basis(Vector3.BACK,1.43*s if upper else -.23*s)*Basis(Vector3.RIGHT,-.49)
			elif upper or turtle:
				b.legs[i][2].basis=Basis(Vector3.RIGHT,-4.47)
			elif g.stage==0:
				b.legs[i][2].basis=Basis(Vector3.BACK,.72*s)*Basis(Vector3.RIGHT,-.32)
			else:
				b.legs[i][2].basis=Basis(Vector3.BACK,-.39*s)*Basis(Vector3.RIGHT,-.23)
	for f in [bottom,top]:
		var idx=int(f==a.cpu)
		var upper=f==top
		var b=f.body
		var other=bottom if upper else top
		var target=b.to_local(other.body.head.global_position)
		for i in 2:
			var s=i*2-1
			var shoulder=b.chest.transform*Vector3(.194*s,.488,0)
			var wrist=Vector3(.29*s,.26,-.64) if upper else Vector3(.21*s,.31,.52)
			var pole=Vector3(s,-.35,.4 if upper else -.44)
			if turtle:
				wrist=Vector3(.32*s,.37,-.66) if upper else Vector3(.24*s,.14,-.47)
			if back:
				wrist=Vector3(.145*s,.509,-.415) if upper else Vector3(.132*s,.611,-.09)
			if f.guard:
				wrist=b.head.position+b.head.basis*Vector3(.107*s,.034,-.172)
			if g.sub!=0:
				wrist=target+Vector3(.21*s,.01,.055)
			if g.striker!=0 and g.fighter(a,g.striker)==f and i==int(g.heavy):
				# Reserve the glove length plus the head radius on approach.
				var direction=shoulder.direction_to(target)
				var reach=shoulder.distance_to(target)-.288
				var contact=shoulder+direction*maxf(.19,reach)
				if turtle or back:
					contact=target+Vector3(s*.278,.06,.025)
				var cocked=shoulder+Vector3(.08*s,.2,.08)
				var lift=smoothstep(0,.24,g.swing)*(1.-smoothstep(.72,1.,g.swing))
				var extend=smoothstep(.22,.50,g.swing)*(1.-smoothstep(.55,.78,g.swing))
				wrist=wrist.lerp(cocked,lift).lerp(contact,extend)
				if target.distance_to(wrist)<.288:
					wrist=target+target.direction_to(wrist)*.288
				pole=Vector3(s,.28,.46)
			b.solve(b.arms[i],shoulder,wrist,pole,.315,.269)
			var hand=b.arms[i][2]
			hand.basis=b.arms[i][1].basis
			if g.striker!=0 and g.fighter(a,g.striker)==f and i==int(g.heavy):
				var aim=hand.position.direction_to(target)
				var power=smoothstep(.12,.45,g.swing)*(1.-smoothstep(.59,.89,g.swing))
				hand.basis=Basis(Quaternion.IDENTITY.slerp(Quaternion(hand.basis.y,aim),power))*hand.basis
		if g.transition<1: b._blend_pose(g.poses[idx],g.transition,false)
		if arc>.0001:
			var side=1. if g.direction==KEY_A else -1.
			var shift=.12 if upper else -.08
			var lift=.077 if upper else .023
			if bridge:
				lift=.15 if upper else .14
			if g.stage==g.MOUNT and upper: lift=.16
			f.position+=g.heading.x*side*(shift*arc+(.25 if upper else -.25)*handoff)
			b.hips.position.y+=lift*arc
			b.chest.position.y+=lift*arc
			var roll=side*(.25*arc+.54*handoff)
			if not upper and bridge: b.chest.rotate_x(.18*arc)
			b.chest.rotate_z(roll)
			for i in 2:
				var s=i*2-1
				var hip=b.hips.transform*Vector3(.098*s,0,0)
				var foot=b.legs[i][2].position
				if upper and g.stage==g.MOUNT and i==1: foot.y+=.39*arc
				var pole=b.legs[i][1].position-hip
				b.solve(b.legs[i],hip,foot,pole,.442,.41,true)
				var shoulder=b._shoulder(i)
				var wrist=b.arms[i][2].position
				if i==0 and upper:
					wrist=wrist.lerp(Vector3(-.37,.17,-.37),arc)
				b.solve(b.arms[i],shoulder,wrist,b.arms[i][1].position-shoulder,.315,.269)
				b.arms[i][2].basis=b.arms[i][1].basis
		SHOT_POSE.attach_head(b)
		b.lower.follow(b)

static func stand(a,g):
	for f in [a.player,a.cpu]:
		var idx=int(f==a.cpu)
		var upper=f==g.fighter(a,g.top)
		var goal=Transform3D(g.heading*Basis(Vector3.UP,PI if upper else 0.),g.anchor+g.heading.z*(-.72 if upper else .72))
		f.transform=g.origins[idx].interpolate_with(goal,g.transition)
		f.pose(0,0)
		f.body._blend_pose(g.poses[idx],g.transition,false)
		if g.stuffed: SHOT_POSE.sprawl(f.body,upper,g.time,g.poses[idx])
		SHOT_POSE.attach_head(f.body)
		f.body.lower.follow(f.body)

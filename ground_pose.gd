extends RefCounted
const SHOT_POSE=preload("res://takedown.gd")

# The bottom fighter's hips define a stable local frame for both bodies.
static func down(a,g):
	var bottom=g.fighter(a,-g.top)
	var top=g.fighter(a,g.top)
	var offset=[Vector3(0,0,-.38),Vector3(.13,0,-.25),Vector3(.43,0,.32),Vector3(0,0,.09)][g.stage]
	var base=g.anchor+g.heading.z*.08
	var orientation=Basis.looking_at(Vector3(0,0,.58)-offset,Vector3.UP)
	for f in [bottom,top]:
		var idx=int(f==a.cpu)
		var upper=f==top
		var b=f.body
		for i in 2: b.torso.set_blend_shape_value(i,0.)
		var goal=Transform3D(g.heading*orientation,base+g.heading*offset) if upper else Transform3D(g.heading,base)
		f.transform=g.origins[idx].interpolate_with(goal,g.transition)
		var breath=sin(g.time*4.)*.012
		b.hips.position=Vector3(0,.49 if upper else .126,0)
		b.hips.basis=Basis(Vector3.RIGHT,-.31 if upper else PI*.5)
		var lean=-1.05 if g.stage==0 else -.82
		if g.sub!=0: lean=-1.31
		if upper and g.striker!=0: lean=lerpf(lean,-1.27,sin(g.swing*PI))
		b.chest.basis=Basis(Vector3.RIGHT,lean if upper else PI*.5+breath)
		b.chest.position=b.hips.position+b.chest.basis.y*.035
		var snap=g.flinch if g.fighter(a,g.striker)!=f else 0.
		b.head.quaternion=(b.chest.basis*Basis(Vector3.RIGHT,(-.17 if upper else -.12)+snap*.6)*Basis(Vector3.UP,snap*1.35)).get_rotation_quaternion()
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
			b.solve(b.legs[i],hip,ankle,pole,.442,.41,true)
			if upper:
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
			if f.guard:
				wrist=b.head.position+b.head.basis*Vector3(.107*s,.034,-.172)
			if g.sub!=0:
				wrist=target+Vector3(.21*s,.01,.055)
			if g.striker!=0 and g.fighter(a,g.striker)==f and i==int(g.heavy):
				# Reserve the glove length plus the head radius on approach.
				var direction=shoulder.direction_to(target)
				var reach=shoulder.distance_to(target)-.288
				var contact=shoulder+direction*maxf(.19,reach)
				var cocked=shoulder+Vector3(.07*s,.24,.14)
				wrist=cocked.lerp(contact,sin(PI*g.swing))
				if target.distance_to(wrist)<.288:
					wrist=target+target.direction_to(wrist)*.288
				pole=Vector3(s,.28,.46)
			b.solve(b.arms[i],shoulder,wrist,pole,.315,.269)
			var hand=b.arms[i][2]
			hand.basis=b.arms[i][1].basis
			if g.striker!=0 and g.fighter(a,g.striker)==f and i==int(g.heavy):
				var aim=hand.position.direction_to(target)
				hand.basis=Basis(Quaternion(hand.basis.y,aim))*hand.basis
		if g.transition<1: b._blend_pose(g.poses[idx],g.transition,false)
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

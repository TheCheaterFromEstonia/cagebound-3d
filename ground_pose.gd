extends RefCounted
const SHOT_POSE=preload("res://takedown.gd")

# The bottom fighter's hips define a stable local frame for both bodies.
static func drive(t):
	return smoothstep(.165,.50,t)*(1.-smoothstep(.54,.99,t))

static func chamber(t):
	return smoothstep(0.,.23,t)*(1.-smoothstep(.23,.54,t))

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
	var taking_back=g.moving>0 and g.BACK in [g.previous,g.stage] and g.TURTLE not in [g.previous,g.stage] and not (g.reverse and g.previous==g.BACK)
	var turtle_turn=g.moving>0 and g.TURTLE in [g.previous,g.stage] and g.BACK not in [g.previous,g.stage] and not g.reverse
	var rolling=(g.reverse and g.moving>0) or taking_back or turtle_turn
	var load_up=g.edge if g.attempt!=0 else 0.
	for f in [bottom,top]:
		var idx=int(f==a.cpu)
		var upper=f==top
		var b=f.body
		for i in 2: b.torso.set_blend_shape_value(i,0.)
		var goal=Transform3D(g.heading*orientation,base+g.heading*offset) if upper else Transform3D(g.heading,base)
		f.transform=goal if rolling else g.origins[idx].interpolate_with(goal,g.transition)
		var breath=sin(g.time*4.)*.012
		var height=.49 if upper else .148
		var lean=-1.05 if g.stage==0 else -.82
		var pitch=-.31 if upper else PI*.5
		if upper:
			lean+=.485*g.posture_amount-.14*load_up
			if g.sub!=0:
				lean=lerpf(lean,-1.30 if g.stage!=g.GUARD else -1.43,g.lock_amount)
			if g.striker==g.top:
				var impact=[-1.19,-1.09,-.99,-.92][g.stage]
				lean+=chamber(g.swing)*(.14 if g.heavy else .055)
				lean=lerpf(lean,impact,drive(g.swing))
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
		var yaw=0.
		if g.sub!=0:
			if g.stage==g.GUARD:
				if upper: height-=.09*g.lock_amount
				else:
					height+=.115*g.lock_amount
					lean+=.095*g.lock_amount
				bank=.24*g.lock_amount if upper else -.14*g.lock_amount
			elif g.stage in [g.HALF,g.SIDE]:
				bank=.34*g.lock_amount if upper else .17*g.lock_amount
			elif g.stage==g.MOUNT:
				bank=.45*g.lock_amount if upper else .08*g.lock_amount
				if upper:
					# Pin the trapped arm with the side of the head, not a
					# vertical press above the defender's face.
					height-=.055*g.lock_amount
					lean-=.49*g.lock_amount
					yaw=.431*g.lock_amount
			elif back:
				lean-=.14*g.lock_amount if upper else -.045*g.lock_amount
		if upper and (turtle or back):
			bank=.23 if back else -.22
		if g.striker!=0 and g.fighter(a,g.striker)==f:
			var side=1. if g.heavy else -1.
			var coil=chamber(g.swing)
			var drop=drive(g.swing)
			yaw+=side*((.24 if g.heavy else .14)*drop-(.34 if g.heavy else .17)*coil)
			bank+=side*(.11*coil-.095*drop)
		b.hips.position=Vector3(0,height,0)
		b.hips.basis=Basis(Vector3.RIGHT,pitch)
		b.chest.basis=Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,bank)*Basis(Vector3.RIGHT,lean)
		b.chest.position=b.hips.position+b.chest.basis.y*.035
		var snap=g.flinch if g.fighter(a,g.flinch_side)==f else 0.
		b.head.quaternion=(b.chest.basis*Basis(Vector3.RIGHT,(.36 if turtle else (-.17 if upper else -.12))+snap*.6)*Basis(Vector3.UP,snap*1.35*(1. if g.heavy else -1.))).get_rotation_quaternion()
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
				ankle=Vector3(.40*s,.109,.29) if upper else Vector3(.20*s,.118,.55)
				pole=Vector3(.37*s,-1,-1)
			elif back:
				ankle=Vector3(.188*s,.44,-.64) if upper else Vector3(.285*s,.08,-.742)
				pole=Vector3(s,.55,0) if upper else Vector3(.24*s,1,0)
			if g.sub!=0 and g.stage==g.GUARD and not upper:
				ankle=ankle.lerp(Vector3(.196,.742,.143) if i==0 else Vector3(.141,.694,-.225),smoothstep(.0,.84,g.lock_amount))
				pole=pole.lerp(Vector3(s,.48,1.),smoothstep(0,.84,g.lock_amount))
			b.solve(b.legs[i],hip,ankle,pole,.442,.41,true)
			if back:
				b.legs[i][2].basis=Basis(Vector3.BACK,2.25*s if upper else -.23*s)*Basis(Vector3.RIGHT,-.49)
			elif upper or turtle:
				b.legs[i][2].basis=Basis(Vector3.RIGHT,-4.47)
			elif g.stage==0:
				var foot=Basis(Vector3.BACK,.72*s)*Basis(Vector3.RIGHT,-.32)
				if g.sub!=0:
					foot=foot.slerp(Basis(Vector3.BACK,-1.45 if i==0 else -.76)*Basis(Vector3.RIGHT,-.21 if i==0 else -1.35),g.lock_amount)
				b.legs[i][2].basis=foot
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
			if upper and g.stage<=g.MOUNT:
				# Keep both hands forward over the chest until one peels off to load.
				pole=pole.lerp(Vector3(.45*s,-.6,.85),g.posture_amount)
				var brace=target+Vector3(.16*s,.225,.28)
				if g.striker==g.top and i!=int(g.heavy):
					# Press the near shoulder while the opposite fist descends.
					var support=b.to_local(other.body.arms[1-i][0].global_position)
					brace=brace.lerp(support+Vector3.UP*.18,drive(g.swing)*.76)
				wrist=wrist.lerp(brace,g.posture_amount)
			if turtle:
				wrist=Vector3(.32*s,.37,-.66) if upper else Vector3(.24*s,.14,-.47)
			if back:
				wrist=Vector3(.145*s,.509,-.415) if upper else Vector3(.132*s,.611,-.09)
			# Stay on a reachable arc even if the guard and post lie on
			# opposite sides of the shoulder. A Cartesian lerp folded the wrist.
			if g.state==g.DOWN:
				var post=wrist-shoulder
				var cover=b.head.position+b.head.basis*Vector3(.107*s,.034,-.172)-shoulder
				var weight=smoothstep(0.,1.,g.guard_blend[idx])
				var radius=lerpf(clampf(post.length(),.265,.563),clampf(cover.length(),.265,.563),weight)
				wrist=shoulder+post.normalized().slerp(cover.normalized(),weight)*radius
			if not upper and g.stage<=g.MOUNT:
				# Brace along the temples. Release the shell to post during transitions.
				var shell=smoothstep(0.,1.,g.guard_blend[idx])
				var brace=smoothstep(0.,1.,g.brace_amount)
				pole=pole.lerp(Vector3(s*lerpf(.18,-.21,shell),1.,-.12),brace)
				var temple=b.head.position+Vector3(s*lerpf(.151,.102,shell),.117+.052*shell,-.036)
				var line=temple-shoulder
				var start=wrist-shoulder
				var reach=lerpf(start.length(),maxf(.267,line.length()),brace)
				wrist=shoulder+start.normalized().slerp(line.normalized(),brace)*reach

			if g.sub!=0:
				var hold=hold_arm(g,b,other.body,upper,i,wrist,pole)
				wrist=hold[0]
				pole=hold[1]
			if g.striker!=0 and g.fighter(a,g.striker)==f and i==int(g.heavy):
				var weight=drive(g.swing)
				var direction=shoulder.direction_to(target)
				var contact=target-direction*.223
				# Lift outside the guard, then turn the shoulder and descend.
				var coil=chamber(g.swing)
				var start=wrist-shoulder
				var reach=contact-shoulder
				var load_dir=Vector3(s*.048,.04,-.275) if g.heavy else Vector3(s*.025,-.16,-.30)
				var radius=lerpf(clampf(start.length(),.265,.563),load_dir.length(),coil)
				radius=lerpf(radius,clampf(reach.length(),.265,.574),weight)
				var path=start.normalized().slerp(load_dir.normalized(),coil)
				path=path.slerp(reach.normalized(),weight)
				wrist=shoulder+path*radius
				pole=pole.lerp(Vector3(.42*s,-.64,.81),maxf(coil,weight))
			b.solve(b.arms[i],shoulder,wrist,pole,.315,.269)
			var hand=b.arms[i][2]
			hand.basis=b.arms[i][1].basis
		if rolling and g.previous==g.GUARD and back:
			arm_drag(f,g,idx,upper)
		elif rolling:
			paired_turn(f,g,idx,upper,taking_back,turtle_turn)
		elif g.transition<1: b._blend_pose(g.poses[idx],g.transition,false)
		if arc>.0001 and not rolling:
			var side=1. if g.direction==KEY_A else -1.
			var shift=.12 if upper else -.08
			if g.stage==g.BACK or g.stage==g.TURTLE:
				shift=.225 if upper else -.11
			elif g.technique=="Knee cut":
				shift=-.24 if upper else .04
			elif g.technique=="Hip escape":
				shift=.036 if upper else -.24
			var lift=.077 if upper else .023
			if bridge:
				lift=.15 if upper else .14
			if g.stage==g.MOUNT and upper: lift=.16
			f.position+=g.heading.x*side*shift*arc
			b.hips.position.y+=lift*arc
			b.chest.position.y+=lift*arc
			var roll=side*.25*arc
			if not upper and bridge: b.chest.rotate_x(.18*arc)
			b.chest.rotate_z(roll)
			for i in 2:
				var s=i*2-1
				var hip=b.hips.transform*Vector3(.098*s,0,0)
				var foot=b.legs[i][2].position
				if upper and g.stage==g.MOUNT and i==1: foot.y+=.39*arc
				if upper and g.technique=="Knee cut" and i==0: foot+=Vector3(-.14,.20,.11)*arc
				if upper and g.technique=="Open guard" and i==1: foot+=Vector3(.09,.12,-.17)*arc
				if not upper and g.technique=="Knee shield" and i==0: foot+=Vector3(.07,.14,.12)*arc
				var pole=b.legs[i][1].position-hip
				b.solve(b.legs[i],hip,foot,pole,.442,.41,true)
				var shoulder=b._shoulder(i)
				var wrist=b.arms[i][2].position
				if i==0 and upper:
					wrist=wrist.lerp(Vector3(-.37,.17,-.37),arc)
				b.solve(b.arms[i],shoulder,wrist,b.arms[i][1].position-shoulder,.315,.269)
				b.arms[i][2].basis=b.arms[i][1].basis
		if g.state==g.DOWN:
			constrain_hinges(b,g)
			if g.moving>0:
				for arm in b.arms:
					var glove=arm[2]
					# Roll the knuckles flat when posting close to the floor.
					var minimum=clampf((.085-glove.position.y)/.117,-1.,1.)
					if glove.basis.y.y<minimum:
						var aim=glove.basis.y.slide(Vector3.UP).normalized()*sqrt(1.-minimum*minimum)+Vector3.UP*minimum
						glove.basis=Basis(Quaternion(glove.basis.y,aim))*glove.basis
		# Aim the knuckles after the elbow constraints have settled.
		if g.striker!=0 and g.fighter(a,g.striker)==f:
			var hand=b.arms[int(g.heavy)][2]
			var aim=hand.position.direction_to(target)
			var power=smoothstep(.12,.45,g.swing)*(1.-smoothstep(.59,.89,g.swing))
			# Grip stays stacked over the forearm, even on a missed punch.
			var turn=hand.basis.y.angle_to(aim)
			var swivel=minf(1.,deg_to_rad(22.)/maxf(turn,.0001))
			hand.basis=Basis(Quaternion.IDENTITY.slerp(Quaternion(hand.basis.y,aim),power*swivel))*hand.basis
		# The elbow hinge defines the bend plane, not the grip. Roll the
		# knuckles outward while loading and turn them over during extension.
		if upper and g.stage<=g.MOUNT and g.posture_amount>0.:
			for i in 2:
				var glove=b.arms[i][2]
				var turn=1.28
				if g.striker==g.top and i==int(g.heavy):
					turn+=.35*chamber(g.swing)-.95*drive(g.swing)
				glove.basis*=Basis(Vector3.UP,(i*2-1)*turn*g.posture_amount)
		SHOT_POSE.attach_head(b)
		b.lower.follow(b)

static func stand(a,g):
	for f in [a.player,a.cpu]:
		var idx=int(f==a.cpu)
		var upper=f==g.fighter(a,g.top)
		var goal=Transform3D(g.heading*Basis(Vector3.UP,PI if upper else 0.),g.anchor+g.heading.z*(-.72 if upper else .72))
		goal.basis=goal.basis.scaled(Vector3.ONE*f.standing_scale)
		f.transform=g.origins[idx].interpolate_with(goal,g.transition)
		f.pose(0,0)
		f.body._blend_pose(g.poses[idx],g.transition,false)
		if g.stuffed: SHOT_POSE.sprawl(f.body,upper,g.time,g.poses[idx])
		SHOT_POSE.attach_head(f.body)
		f.body.lower.follow(f.body)

# Resolve grips in the other fighter's frame, after both trunks have moved.
static func hold_arm(g,b,other,upper,i,wrist,pole):
	var s=i*2-1
	var w=g.lock_amount
	var close=smoothstep(.35,1.,w)
	var target=wrist
	var bend=pole
	match g.stage:
		g.BACK:
			if upper:
				var neck=other.chest.transform*Vector3(0,.595,-.013)
				var grip=Vector3(-.14,.005,-.108+.125*close) if i==1 else Vector3(.028,.116,.153)
				target=b.to_local(other.to_global(neck+grip))
				bend=Vector3(.32,-.26,-1) if i==1 else Vector3(-1,.52,-.25)
			else:
				target=Vector3(.093*s,.684-.025*close,-.17)
				bend=Vector3(s,-1,-.34)
		g.GUARD:
			if upper:
				target=Vector3(.39,.2,-.44) if i==1 else Vector3(.093,.31,-.54)
				bend=Vector3(s,-.31,.1)
			else:
				target=b.to_local(other.head.global_position)+Vector3(.125*s,.074,-.028)
				bend=Vector3(s,-.45,.42)
		g.HALF,g.SIDE:
			# One wrist controlled at the hip, the other arm supporting the grip.
			var pin=Vector3(.365,.187+.135*close,.245)
			if upper:
				var grip=pin+Vector3(-.01,.07,.07) if i==0 else pin+Vector3(-.084,.109,.13)
				target=b.to_local(other.to_global(grip))
				bend=Vector3(s,-.33,.79)
			elif i==1:
				target=pin
				bend=Vector3(1,-.12,.66)
			else:
				target=Vector3(.093,.36,.25)
		g.MOUNT:
			if upper:
				target=b.to_local(other.head.global_position)+Vector3(-.133+.041*s,-.045,.061*s)
				bend=Vector3(s,-.92,-.22)
			else:
				target=Vector3(-.124,.37,.681) if i==1 else Vector3(-.202,.383,.53)
				bend=Vector3(.34,.81,.45) if i==1 else Vector3(-1,-.4,-.23)
	return [wrist.lerp(target,w),pole.lerp(bend,w)]

# Closed guard to back control is a drag around the side, not a sweep.
# Keep the kneeling fighter facing forward while the guard player sits up,
# posts outside the hip and circles. All path points use the same mat frame.
static func arm_drag(f,g,idx,rider):
	var t=g.transition
	var b=f.body
	var mat=Transform3D(g.heading,g.anchor)
	var dest=f.transform
	var src=g.origins[idx]
	var start=mat.affine_inverse()*src
	var finish=mat.affine_inverse()*dest
	var around=sin(PI*t)
	var translate=start.origin.lerp(finish.origin,t)
	var turn=smoothstep(.12,.85,t)
	var yaw=PI*(1.-turn) if rider else 0.
	translate.x+=around*(.475 if rider else -.105)
	f.transform=mat*Transform3D(Basis(Vector3.UP,yaw),translate)
	var local=f.transform.affine_inverse()*mat
	var captured=g.poses[idx]
	var rise=smoothstep(0,.52,t)
	var sit=smoothstep(.34,1.,t)
	var blend=rise if rider else sit
	var bow=around*(.29 if rider else .19)
	b.hips.position=captured[0].origin.lerp(b.hips.position,blend)
	b.hips.position.y+=around*(.052 if rider else .016)
	b.hips.basis=captured[0].basis.slerp(b.hips.basis,blend)
	b.chest.basis=Basis(Vector3.RIGHT,-bow)*captured[1].basis.slerp(b.chest.basis,blend)
	b.chest.position=b.hips.position+b.chest.basis.y*.035
	b.head.basis=b.chest.basis*Basis(Vector3.RIGHT,lerpf(-.12,-.17,t) if rider else lerpf(-.17,-.12,t))
	for i in 2:
		var s=i*2-1
		var ankle=b.legs[i][2]
		var hand=b.arms[i][2]
		var foot0=start*captured[8+6*i]
		var foot1=finish*ankle.transform
		var hand0=start*captured[5+6*i]
		var hand1=finish*hand.transform
		var post=Vector3(-.26,.24,-.39) if i==0 else Vector3(-.034,.27,-.32)
		var step=Vector3(s*.36,.196,.134)
		if rider:
			post=Vector3(.108,.376,-.227) if i==0 else Vector3(.56,.209,.31)
			step=Vector3(.32,.23,.49) if i==0 else Vector3(-.21,.56,.29)
		var k=smoothstep(0.,.50,t)
		var follow=smoothstep(.50,1.,t)
		var wrist=hand0.origin.lerp(post,k).lerp(hand1.origin,follow)
		var foot=foot0.origin.lerp(step,k).lerp(foot1.origin,follow)
		var hip=b.hips.transform*Vector3(.098*s,0,0)
		var knee=local.basis*(start.basis*(captured[7+6*i].origin-captured[6+6*i].origin)).lerp(Vector3(s,.42,-.75),k).lerp(finish.basis*(b.legs[i][1].position-b.legs[i][0].position),follow)
		b.solve(b.legs[i],hip,local*foot,knee,.442,.41,true)
		ankle.basis=local.basis*foot0.basis.slerp(Basis(Vector3.RIGHT,-.9),k).slerp(foot1.basis,follow)
		var pole=(captured[4+6*i].origin-captured[3+6*i].origin).lerp(Vector3(s,-.46,.24),k).lerp(b.arms[i][1].position-b.arms[i][0].position,follow)
		b.solve(b.arms[i],b._shoulder(i),local*wrist,pole,.315,.269)
		hand.basis=b.arms[i][1].basis

# Change top control by rolling both fighters about the same mat axis.
# Interpolate in the moving root frame so a 180 degree facing change cannot
# pull the two torsos apart. Rebuild the hinged chains at every sample.
static func paired_turn(f,g,idx,upper,taking_back,turtle_turn):
	var b=f.body
	var half=g.transition<.5
	var endpoint=g.poses[idx] if half else b._capture_pose()
	var side=1. if g.direction==KEY_A else -1.
	var sign_x=-side if upper else side
	var rot=Basis(Vector3.BACK,sign_x*PI*.5)
	var shared=Transform3D(g.heading,g.anchor)
	if turtle_turn and g.stage==g.TURTLE: shared.basis*=Basis(Vector3.UP,PI)
	if turtle_turn: taking_back=true
	# Preserve world endpoints while both local root bases turn.
	var dest=f.transform
	var root=g.origins[idx].interpolate_with(dest,g.transition)
	f.transform=root
	# Move the escaping shoulder past the opponent before turning in.
	if half and g.reverse:
		var peel=sin(TAU*g.transition)*(.5 if upper else -.5)
		if g.previous==g.BACK: f.position-=g.heading.z*.28*peel
	var local=root.affine_inverse()*shared
	var frame=root.affine_inverse()*(g.origins[idx] if half else dest)
	var end_pose: Array[Transform3D]=[]
	for part in endpoint: end_pose.append(frame*part)
	if taking_back:
		side=1.
		rot=Basis(Vector3.BACK,1.26)
	var center=Vector3(sign_x*.181,.298,-.084 if upper else -.04)
	if taking_back:
		# Defender turns onto a hip. The rider slides behind the near
		# shoulder before sitting up and drawing both hooks inside.
		center=Vector3(.228,.396,.095) if upper else Vector3(-.119,.235,-.015)
	b.hips.transform=local*Transform3D(rot*Basis(Vector3.RIGHT,1.22),center)
	b.chest.basis=local.basis*rot*Basis(Vector3.RIGHT,1.24 if taking_back else 1.59)
	b.chest.position=b.hips.position+b.chest.basis.y*.041
	b.head.quaternion=(b.chest.basis*Basis(Vector3.RIGHT,-.21)).get_rotation_quaternion()
	SHOT_POSE.attach_head(b)
	for i in 2:
		var s=i*2-1
		var high=s*sign_x>0
		var hip=b.hips.transform*Vector3(.098*s,0,0)
		var foot=Vector3(sign_x*.31,.419 if high else .092,-.64)
		var knee=Vector3(-sign_x,.32 if high else -.21,.36)
		if upper and g.technique=="Scissor sweep":
			foot.x=-sign_x*.28 if high else sign_x*.28
			foot.z=-.44 if high else -.76
			knee.x=sign_x if high else -sign_x
		if g.technique=="Trap and roll" and upper:
			foot=Vector3(.23*sign_x,.094 if not high else .38,-.57)
		if taking_back:
			foot=Vector3(-.145,.628,-.376) if i==1 else Vector3(.272,.093,-.54)
			if not upper: foot=Vector3(-.28,.116 if i==0 else .354,-.64)
			knee=Vector3(-.81,.69 if i==1 else -.07,.04)
		b.solve(b.legs[i],hip,local*foot,local.basis*knee,.442,.41,true)
		b.legs[i][2].basis=local.basis*rot*Basis(Vector3.RIGHT,-.51)
		var shoulder=b._shoulder(i)
		var post=Vector3(-sign_x*.14,.567 if high else .119,.37)
		if high and not upper: post=Vector3(.36*sign_x,.38,.28)
		if taking_back:
			post=Vector3(-.299,.48,.36) if i==1 else Vector3(.27,.105,.63)
			if not upper: post=Vector3(-.48,.142 if i==0 else .46,.32)
		b.solve(b.arms[i],shoulder,local*post,local.basis*Vector3(sign_x,s*sign_x,-.58),.315,.269)
		b.arms[i][2].basis=b.arms[i][1].basis
	var w=sin(PI*g.transition)
	var spine=end_pose[1].basis.y.normalized().slerp(b.chest.basis.y.normalized(),w)
	b._blend_pose(end_pose,w,false)
	# Keep the spine on its short arc even when the roll also reverses yaw.
	var correction=Basis(Quaternion(b.chest.basis.y.normalized(),spine.normalized()))
	b.chest.basis=correction*b.chest.basis
	b.head.basis=correction*b.head.basis
	for i in 2:
		var arm=b.arms[i]
		var shoulder=b._shoulder(i)
		b.solve(arm,shoulder,arm[2].position,arm[1].position-shoulder,.315,.269)
		arm[2].basis=arm[1].basis


# Rotate the bend around the socket-to-effector axis. The joint stays on
# its two-bone circle, even when the interpolated pole passes through it.
static func constrain_hinges(b,g):
	for leg in [false,true]:
		for chain in (b.legs if leg else b.arms):
			var socket=chain[0].position
			var joint=chain[1]
			var tip=chain[2].position
			var axis=socket.direction_to(tip)
			var center=socket+axis*(joint.position-socket).dot(axis)
			var radius=joint.position.distance_to(center)
			if radius<.0001: continue
			var bend=(joint.position-center)/radius
			var up=Vector3.UP.slide(axis)
			var limit=PI
			var prior=g.last_hinges.get(joint,null)
			if up.length()>.001:
				var minimum=.079 if leg else .062
				limit=acos(clampf((minimum-center.y)/(radius*up.length()),-1.,1.))
			if limit<PI:
				# Interpolate inside the permitted arc above the mat.
				up=up.normalized()
				var angle=clampf(up.signed_angle_to(bend,axis),-limit,limit)
				if prior!=null:
					var old=b.global_basis.inverse()*prior
					var start=clampf(up.signed_angle_to(old.slide(axis),axis),-limit,limit)
					angle=move_toward(start,angle,12.*g.pose_dt)
				bend=up.rotated(axis,angle)
			elif prior!=null:
				var old=(b.global_basis.inverse()*prior).slide(axis).normalized()
				if old.length_squared()>.5:
					var delta=old.signed_angle_to(bend,axis)
					bend=old.rotated(axis,clampf(delta,-12.*g.pose_dt,12.*g.pose_dt))
			g.last_hinges[joint]=b.global_basis*bend
			if joint.position.distance_to(center+bend*radius)>.0001:
				b.solve(chain,socket,tip,bend,.442 if leg else .315,.41 if leg else .269,leg)
				if not leg: chain[2].basis=joint.basis

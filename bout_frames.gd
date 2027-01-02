extends RefCounted

# A sampled pose includes the root and 15 rig nodes. Half floats keep the two
# complete fighters and HUD in a single ENet datagram, even during grappling.
const STRIDE=20
const FIELDS=["hp","energy","posture","rocked","rock_duration","stun","attack","elapsed","guard","low_guard","phase"]
const MAT=["state","stage","top","attempt","moving","direction","elapsed","window","transition","striker","swing","hit","sub","lock_result","lock_step","lock_time","lock_window","sub_wait","misses","next_try","cursor","center","width","blend","view_angle","notice_time","raised","posture_amount","winner","heavy","lock_round","lock_delay"]
var nodes=[]
var source=[]
var target=[]
var tick=0
var age=0.
var span=.033
var pending=[]
var prediction=Vector3.ZERO
var velocity=Vector3.ZERO

func rig(a):
	if nodes.is_empty():
		for f in [a.player,a.cpu]:
			nodes.append(f)
			nodes.append_array(f.body._pose_nodes())

func capture(a,n,ack):
	rig(a)
	var pose=PackedByteArray()
	pose.resize(nodes.size()*STRIDE)
	var offset=0
	for node in nodes:
		var v=node.position
		var q=node.quaternion
		var s=node.scale
		for x in [v.x,v.y,v.z,q.x,q.y,q.z,q.w,s.x,s.y,s.z]:
			pose.encode_half(offset,x)
			offset+=2
	var stats=PackedFloat32Array([a.round_no,a.seconds,a.score,a.angle])
	for f in [a.player,a.cpu]:
		for field in FIELDS: stats.append(float(f.get(field)))
		stats.append(f.body.injuries.x)
		stats.append(f.body.injuries.y)
		for i in 2: stats.append(f.body.torso.get_blend_shape_value(i))
	for field in MAT: stats.append(float(a.ground.get(field)))
	return var_to_bytes([n,ack,pose,stats,a.banner,a.message,a.ground.technique,a.ground.notice,a.ground.finish,a.ended])

func restore(obj,fields,stats,i):
	for field in fields:
		var value=stats[i]
		match typeof(obj.get(field)):
			TYPE_BOOL: obj.set(field,bool(value))
			TYPE_INT: obj.set(field,int(value))
			_: obj.set(field,value)
		i+=1
	return i

func accept(a,packet):
	var data=bytes_to_var(packet)
	if not data is Array or data.size()!=10 or not data[0] is int or not data[1] is int or data[0]<=tick: return false
	var pose=data[2]
	var stats=data[3]
	rig(a)
	if not pose is PackedByteArray or pose.size()!=nodes.size()*STRIDE: return false
	if not stats is PackedFloat32Array or stats.size()!=4+2*(FIELDS.size()+4)+MAT.size(): return false
	for value in stats:
		if not is_finite(value): return false
	var mat=4+2*(FIELDS.size()+4)
	var stage=int(stats[mat+MAT.find("stage")])
	if stage<0 or stage>=a.ground.POSITIONS.size(): return false
	if stats[mat+MAT.find("attempt")] and int(stats[mat+MAT.find("direction")]) not in a.ground.DIRECTIONS: return false
	if stats[mat+MAT.find("sub")]:
		if not a.ground.HOLDS.has(stage): return false
		if not stats[mat+MAT.find("lock_result")] and int(stats[mat+MAT.find("lock_step")]) not in [0,1,2]: return false
	for j in range(4,9):
		if not data[j] is String: return false
	if not data[9] is bool: return false
	var snap=tick==0 or a.round_no!=int(stats[0]) or (a.banner!="" and data[4]=="")
	span=clampf((data[0]-tick)/60.,.016,.067)
	age=0.
	tick=data[0]
	a.round_no=int(stats[0])
	a.seconds=stats[1]
	a.score=int(stats[2])
	a.angle=stats[3]
	var i=4
	for f in [a.player,a.cpu]:
		i=restore(f,FIELDS,stats,i)
		f.body.injuries=Vector2(stats[i],stats[i+1])
		if f.body.facial_skin: f.body.facial_skin.set_shader_parameter("injury",f.body.injuries)
		for j in 2: f.body.torso.set_blend_shape_value(j,stats[i+2+j])
		i+=4
	restore(a.ground,MAT,stats,i)
	a.banner=data[4]
	a.message=data[5]
	a.ground.technique=data[6]
	a.ground.notice=data[7]
	a.ground.finish=data[8]
	a.ended=data[9]
	if snap:
		a.hud.scorebug.enter()
		prediction=Vector3.ZERO
		pending.clear()
		velocity=Vector3.ZERO
	source.clear()
	target.clear()
	for j in nodes.size():
		var k=j*STRIDE
		var v=Vector3(pose.decode_half(k),pose.decode_half(k+2),pose.decode_half(k+4))
		var q=Quaternion(pose.decode_half(k+6),pose.decode_half(k+8),pose.decode_half(k+10),pose.decode_half(k+12)).normalized()
		var s=Vector3(pose.decode_half(k+14),pose.decode_half(k+16),pose.decode_half(k+18))
		var t=Transform3D(Basis(q).scaled_local(s),v)
		target.append(t)
		var prev=nodes[j].transform
		if nodes[j]==a.cpu: prev.origin-=prediction
		source.append(t if snap else prev)
	while not pending.is_empty() and pending[0][0]<=data[1]: pending.pop_front()
	return true

func render(a,dt,seq,move):
	age+=dt
	var weight=minf(1.,age/span)
	for j in nodes.size():
		nodes[j].transform=source[j].interpolate_with(target[j],weight)
	# Replay only unacknowledged movement. Never predict contact or health.
	if a.ground.active() or a.banner!="" or a.cpu.stun>0 or a.cpu.attack>=4:
		pending.clear()
		velocity=Vector3.ZERO
		prediction=Vector3.ZERO
	else:
		var speed=1.34 if a.cpu.guard or a.cpu.attack>=0 else 2.45
		velocity=velocity.move_toward(move*speed,dt*24.)
		pending.append([seq,velocity*dt])
		if pending.size()>8: pending.pop_front()
		var offset=Vector3.ZERO
		for entry in pending: offset+=entry[1]
		var dest=a.confine(a.cpu.position+offset.limit_length(.24))
		if dest.distance_to(a.player.position)<.79: dest=a.player.position+a.player.position.direction_to(dest)*.79
		prediction=(prediction+velocity*dt).lerp(dest-a.cpu.position,minf(1.,dt*24.)).limit_length(.24)
		a.cpu.position+=prediction
	for f in [a.player,a.cpu]:
		f.body.lower.follow(f.body)
		f.body.expression(dt,f.hp<=0)
	a.venue.crowd.advance(dt)
	a.frame(dt)

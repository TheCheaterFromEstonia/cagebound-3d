extends Control

# A drill uses the arena's fighters, motion, strike windows and swept contacts.
# It never calls conclude() or changes the booked bout.
const C=preload("res://career_content.gd")
const NAMES=["JAB","CROSS","LEAD HOOK","REAR HOOK"]
const KEYS=["LMB","RMB","Q","E"]
const CHAINS=[[0,1,2,1,0],[0,0,1,2,1],[0,1,2,3,0]]
const LANES=[Vector3(-1.5,0,-.8),Vector3(-.6,0,.65),Vector3(-2.,0,.4),Vector3(-.6,0,-1.),Vector3(-1.35,0,.95)]
const INK=Color("0a101df2")
const GOLD=Color("ffd474")
const GREEN=Color("72f5bf")
var arena
var mode
var sequence
var score=0
var step=0
var left=20.
var clock=0.
var started=false
var finished=false
var committed=false
var cue_time=0.
var feedback=""
var sent=false
var lane_offset=0
var held=0.
var marker
var font=ThemeDB.fallback_font

func setup(owner_arena,index):
	arena=owner_arena
	mode=index
	sequence=CHAINS.pick_random().duplicate()
	if mode==1:
		sequence=[KEY_A,KEY_W,KEY_D,KEY_A,KEY_W]
		sequence.shuffle()
	lane_offset=randi_range(0,4)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arena.player.position=Vector3(-.52,0,0)
	arena.cpu.position=Vector3(.52,0,0)
	if mode==1:
		arena.ground.shoot(arena,-1)
		for j in 74: arena.ground.step(arena,1./60)
	if mode==2:
		arena.player.position=Vector3(-1.,0,0)
		arena.cpu.position=Vector3(.85,0,0)
		marker=MeshInstance3D.new()
		var ring=TorusMesh.new()
		ring.inner_radius=.295
		ring.outer_radius=.36
		marker.mesh=ring
		var material=StandardMaterial3D.new()
		material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color=Color("116bca")
		marker.material_override=material
		marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arena.add_child(marker)
		place_marker()
	arena.face_opponent(1)
	for f in [arena.cpu,arena.player]:
		if mode!=1: f.pose(0.,0.)
		f.reset_physics_interpolation()
	arena.frame(1.)
	arena.camera.reset_physics_interpolation()

func place_marker():
	marker.position=LANES[(step+lane_offset)%5]+Vector3.UP*.021
	marker.scale.y=.25
	held=0.

func handle(e):
	if e is InputEventKey and e.keycode==KEY_ESCAPE:
		leave()
		return true
	if committed: return true
	if not started and e is InputEventKey and e.keycode==KEY_ENTER:
		started=true
		arena.audio.cue("bell")
		queue_redraw()
		return true
	if finished and e is InputEventKey and e.keycode==KEY_ENTER:
		leave()
		return true
	if started and not finished and e is InputEventKey:
		var g=arena.ground
		if mode==1 and g.attempt==-1 and e.keycode in g.DIRECTIONS:
			g.handle(arena,e.keycode)
			if not g.attempt: award(true,"STOPPED")
			elif g.misses==2:
				g.attempt=0
				award(false,"MISREAD")
			return true
		if mode==3 and e.keycode==KEY_T and not g.active():
			if sent and clock>=1.13 and clock<=1.68:
				arena.player.energy=100
				g.shoot(arena,1)
				if g.active(): return true
			award(false,"OFF TIMING")
			return true
	if not started or finished or mode!=0: return true
	return e is InputEventKey and e.keycode not in [KEY_Q,KEY_E]

func leave():
	if committed: return
	committed=true
	get_tree().set_meta("menu_page","career")
	get_tree().change_scene_to_file("res://Menu.tscn")

func complete():
	if finished: return
	finished=true
	arena.career.train_session(4 if mode==3 else mode,score)
	arena.audio.cue("bell")
	if marker: marker.hide()
	queue_redraw()

func award(good,caption):
	if good: score+=1
	feedback=caption
	cue_time=.58
	step+=1
	clock=0.
	sent=false
	if step==5: complete()
	elif mode==2: place_marker()

func partner():
	var attack=-1
	var low=false
	if mode==3 and not sent and clock>=.86:
		attack=0
		sent=true
	return {"strike":attack,"low":low,"move":Vector3.ZERO,"block":false,"defend_low":false}

func contact(attacker,event):
	if finished: return
	if mode==0 and attacker==arena.player:
		if event.move==sequence[step]:
			award(true,"CLEAN")
		else:
			feedback="NEXT   /   "+NAMES[sequence[step]]
			cue_time=.6

func grappling(dt):
	var g=arena.ground
	g.cpu_wait=5.
	if not sent and clock>=.82:
		g.start_move(arena,-1,sequence[step])
		sent=true
	if g.attempt==-1 and g.elapsed+dt>=g.window:
		g.attempt=0
		award(false,"LATE")
	g.step(arena,dt)

func entry(dt):
	var g=arena.ground
	g.step(arena,dt)
	if g.state==g.DOWN and g.time>.14:
		g.rise(arena)
		# Interpolate back to center during the stand, before the next rep.
		g.anchor=Vector3.ZERO
		g.heading=Basis(Vector3.UP,PI/2)
	if not g.active():
		award(true,"TAKEDOWN")

func tick(dt):
	if committed or finished or not started: return
	left=maxf(0.,left-dt)
	clock+=dt
	cue_time=maxf(0.,cue_time-dt)
	if left<=0:
		complete()
		return
	if mode==1: grappling(dt)
	elif mode==3 and arena.ground.active():
		clock=0.
		entry(dt)
	else:
		if mode==3: arena.ground.cooldown=maxf(0.,arena.ground.cooldown-dt)
		arena.standing(dt)
	if not finished:
		if mode==3 and clock>1.85: award(false,"LATE")
		elif mode==2:
			var foot=arena.player.position
			foot.y=marker.position.y
			var planted=foot.distance_to(marker.position)<.36 and arena.player.travel.length()<.45
			held=held+dt if planted else 0.
			marker.material_override.albedo_color=Color("169663") if planted else Color("116bca")
			if held>=.17: award(true,"PLANTED")
	arena.frame(dt)
	queue_redraw()

func caption(words,x,y,w,px,tint=Color.WHITE):
	draw_string(font,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_CENTER,w,px,tint)

func _draw():
	var gym=C.GYMS[arena.career.d.coach]
	draw_rect(Rect2(303,26,674,83),INK)
	draw_rect(Rect2(303,26,674*left/20.,3),GOLD)
	caption(gym[0].to_upper()+"     /     "+C.DRILLS[mode].to_upper(),310,59,660,19)
	caption("COACH  "+gym[1].to_upper()+"      /      %02d SEC      /      %d OF 5"%[ceili(left),score],310,89,660,15,GOLD)
	draw_rect(Rect2(246,593,788,104),INK)
	if finished:
		var result=arena.career.error if arena.career.error else "SESSION COMPLETE     /     %d OF 5"%score
		caption(result,250,634,780,22,GREEN)
		caption("Enter    Return to training",250,669,780,17)
	elif not started:
		caption(["Land the calls in order with the mouse, Q and E.","Deny the pass. Match the A, W or D prompt before the bar runs out.","Move with WASD. Stop inside each blue ring.","Read the jab. Tap T on the pullback when the cue turns green."][mode],250,630,780,19)
		caption("Enter    Begin drill        /        Esc    Back to training",250,671,780,18,GOLD)
	else:
		if mode==0:
			for i in 5:
				var x=261+i*153
				var color=GOLD if i==step else (GREEN if i<step else Color("9faac0"))
				caption(NAMES[sequence[i]],x,627,146,16,color)
				caption(KEYS[sequence[i]],x,654,146,17,color)
		elif mode==3 and arena.ground.active():
			caption("DRIVE THROUGH",250,643,780,25,GREEN)
		elif mode==3:
			var opening=clock>=1.13 and clock<=1.68
			caption("T   /   SHOOT" if opening else "READ THE JAB",250,643,780,25,GREEN if opening else GOLD)
		elif mode==1:
			var g=arena.ground
			if g.attempt==-1:
				caption("DENY   /   "+g.technique.to_upper()+"    /    "+g.LETTERS[g.direction],250,638,780,22,GOLD)
				draw_rect(Rect2(429,649,422*(1.-g.elapsed/g.window),4),GREEN)
			else: caption("READ THE PASS",250,638,780,21)
		else:
			caption("WASD    /    Plant your feet inside the blue ring",250,643,780,21,GOLD)
		caption(feedback if cue_time>0 else "Esc    Leave drill",250,684,780,15,GREEN if cue_time>0 else Color("c0c7d2"))

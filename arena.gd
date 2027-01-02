extends Node3D
const Fighter = preload("res://fighter.gd")
const Brain = preload("res://opponent.gd")
var session
var player = Fighter.new()
var cpu = Fighter.new()
var ground = preload("res://ground_game.gd").new()
var brain = Brain.new()
var hud = preload("res://hud.gd").new()
var venue = preload("res://venue.gd").new()
var angle := 0.0
var view_mid:=Vector3.ZERO
var view_yaw:=0.
var view_radius:=4.46
var view_eye:=1.48
var view_aim:=.90
var camera = Camera3D.new()
var seconds := 60.0
var round_no := 1
var banner := "HARBOR FIGHT LEAGUE\nENTER   /   START BOUT"
var message := ""
var ended := false
var paused := false
var career = preload("res://career.gd").new()
var audio = preload("res://fight_audio.gd").new()
var voice = preload("res://voice.gd").new()
var fx = preload("res://fight_fx.gd").new()
var ranked := false
var matchup={}
var opponent_pace=1.
var drill
var rival := "VARGA"
var score := 0
var baseline := 0.0
var debug_view
var meter=preload("res://frame_meter.gd").new()
var debug_layer = CanvasLayer.new()
var history := []
const HISTORY_LIMIT = 24
const ZONES = ["HEAD","CHEST","BODY"]
var slow := false
var frozen := false
var step_once := false
var slow_tick := 0
var sim_tick := 0
var last_event := ""
var crowd_cooldown := 0.0
var cheer_delay := -1.0

func _ready():
	# Don't let input or physics run against a partially constructed scene.
	set_physics_process(false)
	set_process_input(false)
	var failure = CanvasLayer.new()
	failure.layer = 100
	add_child(failure)
	var label = Label.new()
	label.position = Vector2(40, 100)
	label.text = "Scrapbook could not load the arena.\nStartup log: " + OS.get_user_data_dir() + "/logs/godot.log"
	failure.add_child(label)
	if not hud or not venue or not camera or not player or not cpu or not audio or not fx or not voice:
		push_error("Arena initialization failed. Check the first script error in the startup log.")
		return
	var from_menu = get_tree().has_meta("bout_mode")
	if from_menu:
		if get_tree().get_meta("bout_mode")=="private":
			session=get_tree().get_meta("private_bout")
			get_tree().remove_meta("private_bout")
			ground.online=true
			ground.viewer=1 if session.host else -1
			if session.host: audio.played.connect(func(event): session.send(session.SOUND,event.to_ascii_buffer(),false))
		ranked = get_tree().get_meta("bout_mode") == "career"
		get_tree().remove_meta("bout_mode")
	var training=get_tree().get_meta("camp_drill",-1)
	if training>=0 and not session:
		get_tree().remove_meta("camp_drill")
		career=get_tree().get_meta("career_session")
		drill=preload("res://camp_drill.gd").new()
		player.body.profile=career.d.player
		cpu.body.profile=career.d.roster[career.d.contract.get('id',career.d.league*11+9)]
		for f in [player,cpu]:
			f.standing_scale=career.d.player.cm/177.
	if ranked:
		career=get_tree().get_meta("career_session")
		if not career or not career.ready():
			get_tree().change_scene_to_file.call_deferred("res://Menu.tscn")
			return
		player.body.profile=career.d.player
		cpu.body.profile=career.d.roster[career.d.contract.id]
		for f in [player,cpu]:
			f.standing_scale=f.body.profile.cm/177.
			f.scale=Vector3.ONE*f.standing_scale
		player.punch_bonus=career.quality(0)*.075
		player.guard_bonus=career.quality(1)*.15
		player.shot_bonus=career.quality(3)*.27
	if not session and not ranked and not drill and from_menu and get_tree().has_meta("matchup"):
		matchup=get_tree().get_meta("matchup")
		get_tree().remove_meta("matchup")
		opponent_pace=.82+(matchup.levels[1]-50)*.0085
		for i in 2:
			var f=[player,cpu][i]
			var quality=clampf((matchup.levels[i]-60)/40.,0.,1.)
			f.punch_bonus=quality*.075
			f.guard_bonus=quality*.15
		player.body.profile=matchup.cards[0]
		cpu.body.profile=matchup.cards[1]
		for f in [player,cpu]:
			f.standing_scale=f.body.profile.cm/177.
			f.scale=Vector3.ONE*f.standing_scale
	venue.level=career.d.league if ranked else 0
	audio.room_db=[-9.,-4.,0.][venue.level]
	add_child(audio)
	add_child(voice)
	add_child(fx)
	add_child(venue)
	if not from_menu:
		voice.say("intro")
	add_child(camera)
	camera.fov = 37
	for f in [player,cpu]:
		add_child(f)
		if not f.build(f == cpu):
			label.text = "Check athlete.glb, legs.glb, fighter_fade.glb, portrait.glb, mma_glove.glb, striker.json and lower_body.json.\n" + label.text
			return
	var display=ConfigFile.new()
	if display.load("user://settings.cfg")==OK: meter.enabled=display.get_value("display","fps",false)
	add_child(meter)
	add_child(hud)
	hud.overlay.ground=ground
	choose_kits()
	debug_layer.layer = 10
	add_child(debug_layer)
	hud.set_career(career,ranked)
	if matchup:
		hud.overlay.rival_name=matchup.cards[1].name
		hud.overlay.player_name=matchup.cards[0].name.get_slice(" ",1).to_upper()
		hud.scorebug.player_name=hud.overlay.player_name
		hud.scorebug.division=career.Content.DIVISIONS[matchup.division].to_upper()+" BOUT"
	corners()
	frame(1)
	failure.hide()
	failure.queue_free()
	set_process_input(true)
	set_physics_process(true)
	if drill:
		banner=""
		hud.hide()
		debug_layer.add_child(drill)
		drill.setup(self,training)
	elif session:
		hud.overlay.player_name="HOST"
		hud.overlay.rival_name="Guest"
		rival="GUEST"
		hud.scorebug.player_name="HOST"
		banner="LOADING OPPONENT"
		if not session.host: session.send(session.READY)
		frame(1)
	elif from_menu:
		begin_round()

func choose_kits():
	var palette=career.SHORTS
	var index=career.shorts_index if ranked or drill else randi_range(0,palette.size()-1)
	if session: index=0
	if matchup: index=matchup.kits[0]
	var primary=Color(palette[index][1])
	var alternatives=[]
	for kit in palette:
		var color=Color(kit[1])
		if Vector3(primary.r-color.r,primary.g-color.g,primary.b-color.b).length()>.57:
			alternatives.append(color)
	player.body.lower.shorts_material.albedo_color=primary
	var second=alternatives[0] if session else alternatives.pick_random()
	if ranked:
		second=Color(palette[career.contrast_kit(index,cpu.body.profile.kit)][1])
	if matchup: second=Color(palette[matchup.kits[1]][1])
	cpu.body.lower.shorts_material.albedo_color=second

func corners():
	ground.reset()
	hud.overlay.blitz=false
	crowd_cooldown=0
	cheer_delay=-1
	venue.crowd.react(0)
	history.clear()
	if debug_view:
		debug_view.page=0
	last_event=""
	slow=false
	frozen=false
	step_once=false
	player.position = Vector3(-1.65,0,0)
	cpu.position = -player.position
	face_opponent(1)
	for f in [player,cpu]:
		f.scale=Vector3.ONE*f.standing_scale
		f.momentum=Vector3.ZERO
		f.body.velocity=Vector2.ZERO
		f.body.recoil=Vector2.ZERO
		f.body.cover=0
		f.reset_exchange()
		f.rocked=0.
		f.rock_duration=0.
		f.guard = false
		f.stun = 0
		f.energy = 100
		f.posture = 100
		f.pose(0,0)
		f.reset_physics_interpolation()
	baseline = player.hp-cpu.hp
	brain = Brain.new()
	if ranked or matchup:
		brain.style=cpu.body.profile.style
		ground.style=brain.style
		ground.shot_wait=[29.,32.,9.,24.,16.,12.][brain.style]
	message = ""
	seconds = 60

func debugging():
	return debug_view!=null and debug_view.visible

func debug_key(code):
	# A broken optional overlay must not prevent a normal bout from starting.
	if code not in [KEY_F3,KEY_F4,KEY_F5,KEY_F6]:
		return debugging() and debug_view.handle_key(code)
	if debug_view==null:
		var script_file=load("res://combat_debug.gd")
		if not script_file or not script_file.can_instantiate():
			push_error("Combat inspector could not load.")
			return true
		debug_view=script_file.new()
		debug_layer.add_child(debug_view)
		debug_view.setup(self)
		debug_view.hide()
	if code==KEY_F3 and debugging():
		debug_view.hide()
		slow=false
		frozen=false
		step_once=false
		slow_tick=0
		return true
	debug_view.show()
	match code:
		KEY_F4:
			slow=not slow
			slow_tick=0
		KEY_F5:
			frozen=not frozen
			step_once=false
		KEY_F6:
			frozen=true
			step_once=true
	return true

func begin_round():
	hud.scorebug.enter()
	player.stamina_bonus = career.stamina_bonus() if ranked else 0
	rival = hud.overlay.opponent_short()
	audio.cue("bell")
	voice.say("round_%d" % round_no)
	corners()
	angle = 0
	banner = ""
	frame(1)
	camera.reset_physics_interpolation()

func _input(e):
	if not e.is_pressed() or e.is_echo():
		return
	if session:
		if e is InputEventKey:
			if e.keycode==KEY_ESCAPE or (ended and e.keycode in [KEY_ENTER,KEY_M]):
				session.close()
				get_tree().set_meta("menu_page","multiplayer")
				get_tree().change_scene_to_file("res://Menu.tscn")
			elif e.keycode==KEY_TAB: hud.overlay.show_controls=not hud.overlay.show_controls
			elif e.keycode==KEY_F3: debug_key(KEY_F3)
			else: session.input_event(self,e)
		else: session.input_event(self,e)
		return
	if drill and drill.handle(e): return
	if e is InputEventKey:
		if debug_key(e.keycode):
			return
		if banner.begins_with("HARBOR") and e.keycode==KEY_C:
			get_tree().set_meta("menu_page","career")
			get_tree().change_scene_to_file("res://Menu.tscn")
			return
		if (e.keycode==KEY_M and (paused or ended)) or (e.keycode==KEY_ESCAPE and ended):
			get_tree().change_scene_to_file("res://Menu.tscn")
			return
		if e.keycode == KEY_TAB:
			hud.overlay.show_controls = not hud.overlay.show_controls
			return
		if e.keycode == KEY_ESCAPE and (paused or banner == ""):
			paused = not paused
			banner = "PAUSED\nESC   /   RESUME" if paused else ""
			return
		if e.keycode == KEY_ENTER and banner != "" and not paused:
			if ended:
				player.hp = 100
				cpu.hp = 100
				player.body.clear_face()
				cpu.body.clear_face()
				round_no = 1
				score = 0
				ended = false
				choose_kits()
				if ranked:
					get_tree().set_meta("menu_page","career")
					get_tree().change_scene_to_file("res://Menu.tscn")
					return
			begin_round()
			return
	if banner != "":
		return
	if e is InputEventKey and ground.handle(self,e.keycode):
		return
	if ground.active():
		if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			ground.handle(self,KEY_J if e.button_index==MOUSE_BUTTON_LEFT else KEY_K)
		return
	var move_id=-1
	if e is InputEventMouseButton:
		move_id=[MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT].find(e.button_index)
	elif e is InputEventKey:
		var strikes={KEY_Q:2,KEY_E:3,KEY_R:4,KEY_F:5}
		move_id=strikes.get(e.physical_keycode,strikes.get(e.keycode,-1))
	if move_id==5 and e is InputEventKey and (e.shift_pressed or Input.is_key_pressed(KEY_SHIFT)):
		move_id=Fighter.HEAD_KICK
	player.request(move_id,Input.is_key_pressed(KEY_SPACE))

func confine(p):
	for i in 8:
		var normal = Vector3.RIGHT.rotated(Vector3.UP,i*PI/4)
		p -= normal*maxf(0,p.dot(normal)-3.86)
	return p

func advance(f,motion,dt):
	var step_delta=f.hook_step(motion)
	var speed = 1.34 if f.guard else 2.45
	if f.attack in [0,1,2,3]:
		speed=[1.94,1.52,1.34,1.18][f.attack]
		if f.phase==Fighter.Phase.ACTIVE:
			speed*=.72
		if f.hook_stride>0 and f.hook_progress<1.0:
			motion=motion.slide(f.basis.z)
	elif f.attack>=4:
		speed=0
		if f.attack==Fighter.HEAD_KICK and not f.interrupt:
			var progress=smoothstep(.02,.245,f.elapsed)
			step_delta-=f.basis.z*f.setup_stride*(progress-f.setup_progress)
			f.setup_progress=progress
	if f.stun>0:
		speed=0
		step_delta=Vector3.ZERO
	var target = motion*speed
	var brake = target.length_squared() < f.travel.length_squared() or target.dot(f.travel)<0
	f.travel = f.travel.move_toward(target,(32.0 if brake else 21.0)*dt)
	f.position = confine(f.position+step_delta+(f.travel+f.momentum)*dt)
	f.momentum *= exp(-11*dt)

func face_opponent(dt):
	for f in [player,cpu]:
		if dt>=1 or (f.hp>0 and (f.attack<0 or f.phase==Fighter.Phase.LOAD or f.phase==Fighter.Phase.RECOVER)):
			var dest=cpu if f==player else player
			var heading=f.position.direction_to(dest.position)
			f.rotation.y=lerp_angle(f.rotation.y,atan2(-heading.x,-heading.z),minf(1,dt*22))

func frame(dt):
	meter.visible=meter.enabled and not debugging()
	var mid = (player.position+cpu.position)*.5
	var gap = player.position-cpu.position
	var intro = banner.begins_with("HARBOR")
	var aspect=maxf(.5,get_viewport().get_visible_rect().size.aspect())
	var target=atan2(gap.z,-gap.x)
	# Movement inputs use this heading. Keep the visual follow independent.
	angle=lerp_angle(angle,target,minf(1,dt*8))
	var floor_mix=ground.blend if ground.active() else 0.
	var fallen=not ground.active() and (player.hp<=0 or cpu.hp<=0)
	var height=maxf(player.standing_scale,cpu.standing_scale)
	var snap=dt>=1.
	var follow=1. if snap else 1.-exp(-dt*9.)
	var special=intro or drill!=null
	var lens=37. if special else lerpf(34.,37.,floor_mix)
	var eye=2.22 if special else 1.48*height
	var aim=.90 if special else .90*height
	var radius=4.42 if special else 4.46*height
	if fallen and not special:
		eye=2.20*height
		aim=.78*height
		radius=4.95*height
		lens=36.
	# Hold the lens steady through punches. Pull back for wide spacing.
	var margin=.76 if special else .69*height
	var fit=(gap.length()*.5+margin)/(aspect*tan(deg_to_rad(lens*.5))*.91)
	radius=maxf(radius,fit)
	if drill and drill.mode==2: radius=maxf(radius,5.55)
	if intro:
		radius=4.35
		eye=1.56
		aim=.79
	elif ground.active():
		eye=lerpf(eye,3.05,floor_mix)
		aim=lerpf(.73*height,.28,floor_mix)
		radius=lerpf(radius+.38*height,2.52,floor_mix)
	var yaw=0. if intro else lerp_angle(angle,ground.view_angle,floor_mix)
	# Interpolate polar coordinates to avoid diving toward the fighters on turns.
	var zoom=1. if snap else 1.-exp(-dt*(10. if radius>view_radius else 5.5))
	view_radius=lerpf(view_radius,radius,zoom)
	view_eye=lerpf(view_eye,eye,follow)
	view_aim=lerpf(view_aim,aim,follow)
	view_yaw=lerp_angle(view_yaw,yaw,follow)
	view_mid=view_mid.lerp(mid,follow)
	camera.fov=lerpf(camera.fov,lens,follow)
	camera.position=view_mid+Vector3(0,view_eye,view_radius).rotated(Vector3.UP,view_yaw)
	camera.look_at(view_mid+Vector3.UP*view_aim)
	# Clip the near-side audience when the orbit passes behind their seats.
	var eye_distance=Vector2(camera.position.x,camera.position.z).length()
	var nearest=minf(camera.position.distance_to(player.position),camera.position.distance_to(cpu.position))
	camera.near=clampf(eye_distance-4.1,.05,maxf(.05,minf(view_radius,nearest)-1.65))

	venue.track(camera.position)
	if session and session.host:
		banner=banner.replace("YOU WIN","HOST WINS").replace("ENTER   /   REMATCH","ENTER / MENU").replace("ENTER   /   NEXT ROUND","STARTING SOON")
	hud.refresh(player,cpu,round_no,seconds,message,banner)

func _physics_process(dt):
	if session and not session.tick(self,dt,session.controls()): return
	simulate(dt)
	if session: session.publish(self)

func simulate(dt):
	if drill:
		drill.tick(dt)
		return
	if frozen and not step_once:
		return
	if slow and not step_once:
		slow_tick=(slow_tick+1)%4
		if slow_tick!=0:
			return
	step_once=false
	sim_tick+=1
	if not paused:
		for f in [player,cpu]: f.body.expression(dt,f.hp<=0)
		venue.crowd.advance(dt)
		crowd_cooldown=maxf(0,crowd_cooldown-dt)
		if cheer_delay>0:
			cheer_delay-=dt
			if cheer_delay<=0:
				audio.cue("cheer",.35)
	if banner != "":
		if not ground.active() and (ended or banner.begins_with("HARBOR")):
			for f in [player,cpu]:
				var was_down=f.ragdoll.mat_hit
				if ended and f.hp>0:
					f.pending=-1
					f.tick(dt,false)
				f.pose(dt,0)
				if f.hp<=0 and not was_down and f.ragdoll.mat_hit:
					audio.cue("mat",.95)
		frame(dt)
		return
	seconds = maxf(0,seconds-dt)
	player.recover(dt)
	cpu.recover(dt)
	message = ""
	if not ground.step(self,dt):
		standing(dt)
	hud.overlay.blitz=brain.blitz_timer>0
	if ground.winner!=0:
		ended=true
		conclude(ground.winner,"ko" if ground.finish=="TKO" else "submission")
		banner=("YOU WIN" if ground.winner==1 else rival+" WINS")+"   /   "+(ground.finish_hold if ground.finish_hold!="" else ground.finish)+"\nENTER   /   REMATCH"
	elif minf(player.hp,cpu.hp)<=0:
		ended = true
		if cpu.hp<=0 and player.hp<=0:
			conclude(0,"ko")
			banner="DOUBLE KO   /   DRAW\nENTER   /   REMATCH"
			frame(dt)
			return
		conclude(1 if cpu.hp<=0 else -1,"ko")
		banner = ("YOU WIN" if cpu.hp<=0 else rival+" WINS")+"   /   KO\nENTER   /   REMATCH"
	elif seconds<=0:
		score += signi(roundi((player.hp-cpu.hp-baseline)*100))
		if round_no == 3:
			ended = true
			conclude(signi(score),"decision")
			banner = ("DRAW" if score==0 else ("YOU WIN" if score>0 else rival+" WINS"))+"   /   DECISION\nENTER   /   REMATCH"
		else:
			audio.cue("bell")
			player.rest_between_rounds()
			cpu.rest_between_rounds()
			round_no += 1
			banner = "ROUND %d\nENTER   /   NEXT ROUND" % round_no
	frame(dt)


func standing(dt):
	var ai = null if session else drill.partner() if drill else brain.decide(dt*(career.difficulty() if ranked else opponent_pace),cpu,player)
	player.opponent_distance=player.position.distance_to(cpu.position)
	cpu.opponent_distance=player.opponent_distance
	player.tick(dt,Input.is_key_pressed(KEY_SHIFT),Input.is_key_pressed(KEY_SPACE))
	if session:
		cpu.tick(dt,bool(session.held&16),bool(session.held&32))
	else:
		cpu.request(ai.strike,ai.low)
		cpu.tick(dt,ai.block,ai.defend_low)
	var motion = Vector3(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),0,int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))).normalized()
	var p_start=player.position
	var c_start=cpu.position
	if drill and drill.mode!=2: motion=Vector3.ZERO
	advance(player,motion.rotated(Vector3.UP,angle),dt)
	advance(cpu,session.motion(session.held,angle) if session else ai.move,dt)
	var gap = player.position-cpu.position
	if gap.length()<.79:
		var push = gap.normalized()*(.79-gap.length())
		player.position = confine(player.position+push*.5)
		cpu.position = confine(cpu.position-push*.5)
	face_opponent(dt)
	player.track_head(cpu)
	cpu.track_head(player)
	player.move_speed=p_start.distance_to(player.position)/dt
	cpu.move_speed=c_start.distance_to(cpu.position)/dt
	player.pose(dt,player.move_speed)
	cpu.pose(dt,cpu.move_speed)
	var a=player.sample_contact(cpu,dt)
	var b=cpu.sample_contact(player,dt)
	player.stop_at_surface(cpu,a)
	cpu.stop_at_surface(player,b)
	# Resolve both contacts from the same frame, including trades and double knockouts.
	if not a.is_empty():
		player.landed=true
	if not b.is_empty():
		cpu.landed=true
	if not a.is_empty():
		contact(player,cpu,a)
	if not b.is_empty():
		contact(cpu,player,b)
	if player.whiff or cpu.whiff:
		audio.cue("swing",.6)
		for f in [player,cpu]:
			if f.whiff and f.attack>=0:
				record_event({"tick":sim_tick,"attacker":"P1" if f==player else "CPU",
					"move":Fighter.LABELS[f.attack],"result":"MISS","zone":"","damage":0.0,
					"gap":f.min_gap,"speed":f.peak_speed})

func conclude(outcome,event):
	cheer_delay=-1
	if event=="ko":
		venue.crowd.react(1.0)
	if ranked:
		career.finish(outcome,event)
	audio.cue("ko" if event=="ko" else "bell")
	voice.say(event)

func record_event(entry):
	history.push_front(entry)
	if history.size()>HISTORY_LIMIT:
		history.pop_back()
	if debugging():
		debug_view.page=0
		if debug_view.break_on_hit and entry.has("point"):
			frozen=true

func contact(attacker,defender,event):
	if drill:
		audio.cue("block" if event.blocked else "punch",.6)
		if not event.blocked: defender.body.impact(Vector3.BACK,.36)
		drill.contact(attacker,event)
		return
	var hp_before=defender.hp
	var guard_before=defender.posture
	var i=event.move
	message=defender.receive(event)
	last_event="#%d %s %s / %s / %s" % [sim_tick, "P1" if attacker==player else "CPU", Fighter.LABELS[i], ZONES[event.zone],message]
	var strength=[.55,.81,.90,1.0,.62,.94,1.02][i]*event.power
	var kind=["punch","punch","hook","hook","teep","kick","kick"][i]
	if event.zone!=0 and i<4:
		kind="body"
	if defender.hp>0 and not event.blocked and crowd_cooldown<=0 and (event.counter or strength>=.78):
		venue.crowd.react(.68 if event.counter else .44)
		crowd_cooldown=2.8
		cheer_delay=.21
	if message=="BLOCK":
		kind="block"
		strength*=.42
	var forward=(defender.position-attacker.position).normalized()
	var side_sign=-1 if Fighter.limb_index(i)==1 else 1
	var lateral=forward.cross(Vector3.UP)*side_sign
	var impulse=forward
	if i in [2,3,5,Fighter.HEAD_KICK]:
		impulse=(forward+lateral*.85).normalized()
	# A crisp jab kicks the head back and sounds sharp without increasing
	# damage, pushback or stun. A crowded jab retains its soft contact.
	var feedback=strength
	if event.zone==0 and not event.blocked:
		if i==0:
			feedback+=.42*smoothstep(.55,1.06,event.power)
		defender.body.impact(defender.body.global_basis.inverse()*impulse,feedback)
		defender.body.mark_face(defender.body.head.to_local(event.point).x,hp_before-defender.hp)
	if defender.hp<=0:
		defender.ragdoll.begin(defender.body,defender.body.global_basis.inverse()*impulse*strength*2.6)
	defender.momentum+=impulse*strength*(4.35 if i==4 else .68)
	defender.body.velocity+=Vector2(1.05 if event.zone==0 else -.88,side_sign*(.98 if i in [2,3,5,Fighter.HEAD_KICK] else .32))*strength
	record_event({"tick":sim_tick,"attacker":"P1" if attacker==player else "CPU",
		"move":Fighter.LABELS[i],"zone":ZONES[event.zone],"point":event.point,
		"result":"KO" if defender.hp<=0 else ("HIT" if message==Fighter.LABELS[i] else message),
		"damage":hp_before-defender.hp,"posture":guard_before-defender.posture,
		"cue":kind,"power":event.power,"strength":strength,"impulse":impulse,"speed":event.speed,
		"probe":event.probe,"fraction":event.fraction,"stun":defender.stun})
	audio.cue(kind,feedback)
	if not event.blocked and (event.zone==0 or defender.hp<=0):
		fx.impact(event.point,impulse,"ko" if defender.hp<=0 else kind)

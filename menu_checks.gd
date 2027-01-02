extends SceneTree

var failed = false
var capture_size := Vector2i.ZERO
var visual = DisplayServer.get_name()!="headless"

func _initialize():
	run.call_deferred()

func check(ok,label):
	print("PASS " if ok else "FAIL ",label)
	failed = failed or not ok

func tap(code):
	for down in [true,false]:
		var key = InputEventKey.new()
		key.keycode = code
		key.pressed = down
		Input.parse_input_event(key)
	Input.flush_buffered_events()
	await process_frame
	await process_frame

func click(point):
	for down in [true,false]:
		var mouse=InputEventMouseButton.new()
		mouse.button_index=MOUSE_BUTTON_LEFT
		mouse.pressed=down
		mouse.position=root.get_final_transform()*point
		Input.parse_input_event(mouse)
	Input.flush_buffered_events()
	await process_frame
	await process_frame

func shot(label):
	if not visual: return
	await RenderingServer.frame_post_draw
	var pic=root.get_texture().get_image()
	if capture_size == Vector2i.ZERO:
		capture_size = pic.get_size()
		print("Capture size ",capture_size)
	if capture_size != pic.get_size():
		check(false,"Unexpected resolution change at "+label)
	check(pic.save_png("res://dist/"+label+".png")==OK,label)

func hold(code,down):
	if Input.is_key_pressed(code)==down: return
	var key=InputEventKey.new()
	key.pressed=down
	key.keycode=code
	key.physical_keycode=code
	Input.parse_input_event(key)
	Input.flush_buffered_events()

func practice(arena,i):
	arena.set_physics_process(false)
	var d=arena.drill
	await tap(KEY_ENTER)
	check(d.started and d.mode==i,"Camp drill started")
	for tick in 1240:
		if d.finished: break
		if i==0 and tick%48==4:
			var move=d.sequence[d.step]
			var key=InputEventKey.new()
			var mouse=InputEventMouseButton.new()
			if move<2:
				mouse.button_index=move+1
				mouse.pressed=true
				arena._input(mouse)
			else:
				key.keycode=KEY_Q if move==2 else KEY_E
				key.pressed=true
				arena._input(key)
		if i==1 and arena.ground.attempt==-1 and arena.ground.elapsed>.38:
			var key=InputEventKey.new()
			key.keycode=arena.ground.direction
			key.pressed=true
			arena._input(key)
		if i==3 and d.clock>1.17:
			var key=InputEventKey.new()
			key.keycode=KEY_T
			key.pressed=true
			arena._input(key)
		if i==2:
			var goal=(d.marker.position-arena.player.position).rotated(Vector3.UP,-arena.angle)
			hold(KEY_A,goal.x<-.13)
			hold(KEY_D,goal.x>.13)
			hold(KEY_W,goal.z<-.13)
			hold(KEY_S,goal.z>.13)
		d.tick(1./60)
		if tick==(112 if i==3 else 62): await shot("drill"+str(i))
	for code in [KEY_SHIFT,KEY_SPACE,KEY_A,KEY_D,KEY_W,KEY_S]: hold(code,false)
	check(d.score==5 and d.finished,"Drill %d actual controls score %d / 5"%[i,d.score])
	await tap(KEY_ENTER)
	for j in 3: await process_frame

func run():
	var resume=OS.get_environment("CAGEBOUND_TEST_RELOAD")
	if resume.begins_with("user://career_tests/menu-"):
		var file=preload("res://career.gd").new(resume)
		check(file.load_slot(1) and file.d.player.name=="Jules Banks" and file.d.history.size()==1 and file.wins==1 and file.d.skills==[64,62,61,61] and file.rival_id()==9 and file.d.posts.any(func(a): return a.liked) and file.d.offers.size()==2,"Fresh process loaded record, skills, history and offers")
		print(ProjectSettings.globalize_path(file.file_name(1)))
		quit(int(failed))
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://dist"))
	seed(456)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var menu=current_scene
	check(menu.page=="home" and menu.art.size()==3,"Clubhouse boot")
	await shot("home")
	await tap(KEY_ENTER)
	check(menu.page=="exhibition","Enter opens Exhibition")
	check(menu.page=="exhibition" and menu.broadcast.cards.size()==2,"Exhibition tape")
	for i in 8:
		menu.screen.find_child("Heavier",true,false).pressed.emit()
		await process_frame
	check(menu.broadcast.division==1,"Eight exhibition divisions")
	await create_timer(.48).timeout
	await shot("exhibition")
	await tap(KEY_ESCAPE)
	for page in ["settings","credits","career"]:
		var id = "CareerMode" if page=="career" else page.capitalize()
		if page=="settings":
			await click(menu.screen.get_node(id).get_global_rect().get_center())
		else:
			menu.screen.get_node(id).grab_focus()
			await tap(KEY_ENTER)
		check(menu.page==page,page)
		if page=="settings":
			check(menu.screen.find_child("Crowd",true,false) is HSlider,"Audio settings")
			var before=menu.options.levels.duplicate()
			menu.options.levels[1]=0
			menu.options.apply_audio()
			check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Crowd")),"Mute crowd separately")
			var path="res://dist/settings-check.cfg"
			var test_options=preload("res://game_settings.gd").new(path)
			test_options.fps=true
			test_options.levels[1]=31
			check(test_options.save()==OK and preload("res://game_settings.gd").new(path).levels[1]==31,"Saved crowd level reloads independently")
			check(preload("res://game_settings.gd").new(path).fps,"FPS setting persisted")
			var real=menu.options
			menu.options=test_options
			var toggle=menu.screen.find_child("fps",true,false)
			toggle.pressed.emit()
			check(not menu.meter.enabled and not menu.meter.visible,"Counter off")
			toggle.pressed.emit()
			check(menu.meter.visible and menu.meter.enabled,"Counter on")
			menu.options=real
			menu.meter.enabled=real.fps
			menu.meter.visible=real.fps
			toggle.text=menu.display_text("fps")
			menu.options.levels=before
			menu.options.apply_audio()
			for bus in menu.options.BUSES:
				check(AudioServer.get_bus_index(bus)>=0,bus+" bus")
		await shot(page)
		await tap(KEY_ESCAPE)
		check(menu.page=="home","Esc returns to menu")
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	for i in 4: await process_frame
	var arena=current_scene
	if not arena or arena==menu:
		push_error("Exhibition did not start")
		quit(1)
		return
	check(not arena.ranked and arena.banner.is_empty(),"Exhibition live")
	check(arena.matchup.levels.size()==2 and arena.player.body.profile.name==arena.matchup.cards[0].name,"Tape selection reaches cage")
	if visual:
		check(arena.audio.roar.bus=="Crowd" and arena.audio._players_by_category["punch"][0].bus=="Effects" and arena.voice._player.bus=="Announcer","Live mix routing")
	arena.set_physics_process(false)
	check(arena.hud.overlay.promotion_mark=="HFL","Harbor exhibition")
	arena.hud.set_process(false)
	var bug = arena.hud.scorebug
	check(bug.face.get_font_name()=="Chakra Petch","Broadcast typeface")
	arena.begin_round()
	bug.advance(.23)
	check(bug.wings[0].position.x==192 and bug.wings[1].position.x==-192,"Names start clipped")
	await shot("score-center")
	bug.advance(.13)
	check(bug.wings[0].position.x>0 and bug.wings[0].position.x<192 and bug.wings[1].position.x==-bug.wings[0].position.x,"Names slide out together")
	await shot("score-enter")
	bug.advance(.60)
	check(bug.wings[0].position.x==0 and bug.wings[1].position.x==0,"Names settled")
	for i in 3:
		arena.round_no=i+1
		arena.seconds=39
		arena.frame(1)
		await shot("score"+str(i+1))
	await tap(KEY_ESCAPE)
	check(arena.paused,"Pause")
	arena.frame(1)
	check(not bug.visible,"Scorebug hidden on pause")
	await tap(KEY_ESCAPE)
	arena.frame(1)
	check(bug.visible and bug.elapsed==bug.DURATION,"Resume without replay")
	await tap(KEY_ESCAPE)
	await tap(KEY_M)
	for i in 3: await process_frame
	menu=current_scene
	check(menu.page=="home","M returns to menu")
	var path="user://career_tests/menu-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	menu.career=preload("res://career.gd").new(path)
	menu.screen.get_node("CareerMode").grab_focus()
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	check(menu.hub.tab=="Create","New slot")
	await shot("new-fighter")
	menu.hub.name_field.text="Jules Banks"
	menu.hub.name_field.text_changed.emit("Jules Banks")
	for i in 6:
		menu.screen.get_node("Next3").pressed.emit()
		menu.screen.get_node("Next4").pressed.emit()
		await process_frame
		if i in [0,2,4]: await shot("hair"+str(i))
	menu.screen.get_node("Next1").pressed.emit()
	menu.screen.get_node("Create").pressed.emit()
	check(menu.career.slot==1 and menu.career.d.player.name=="Jules Banks","Create fighter")
	await shot("dashboard")
	check(menu.screen.get_node("League1").disabled,"Northstar locked on dashboard")
	menu.career.wins=2
	menu.hub.go("Home")
	await shot("promotion")
	menu.screen.get_node("League1").pressed.emit()
	check(menu.career.d.league==1 and menu.screen.has_node("NextAction"),"Sign from dashboard")
	menu.screen.get_node("League0").pressed.emit()
	menu.career.wins=0
	menu.hub.go("Home")
	menu.screen.get_node("NextAction").pressed.emit()
	await shot("offers")
	var world=menu.career
	var snapshot=world.d.duplicate(true)
	world.d.offers[0].id=world.ladder()[0]
	world.d.offers[0].stake="Title fight"
	world.d.roster[world.ladder()[0]].name="Marek Nash"
	world.d.roster[world.d.offers[1].id].name="Alexandru Montgomery"
	menu.hub.go("Office")
	await shot("champion")
	world.d=snapshot
	menu.hub.go("Office")
	for i in range(1,7):
		menu.screen.get_node("Tab"+str(i)).pressed.emit()
		if i==2: menu.screen.get_node("Gym2").pressed.emit()
		await shot("hub"+str(i))
	menu.screen.get_node("Tab5").pressed.emit()
	menu.screen.get_node("Sponsor").pressed.emit()
	check(menu.career.d.player.sponsor==1,"Choose sponsor")
	menu.screen.get_node("EditStyle").pressed.emit()
	menu.screen.get_node("Next6").pressed.emit()
	menu.screen.get_node("ApplyStyle").pressed.emit()
	check(menu.career.d.player.dye==1 and menu.career.d.player.name=="Jules Banks","Edit active fighter")
	menu.screen.get_node("Tab0").pressed.emit()
	await click(menu.screen.get_node("Book0").get_global_rect().get_center())
	var career=menu.career
	check(career.d.sessions==3 and career.cash==180,"Sign with chosen gym")
	await shot("camp")
	menu.screen.get_node("Press").pressed.emit()
	await shot("press")
	for i in 3: menu.screen.get_node("Answer2").pressed.emit()
	check(not career.d.press and career.d.fans==120,"Three press replies")
	menu.screen.get_node("Drill0").pressed.emit()
	await scene_changed
	await tap(KEY_ESCAPE)
	for j in 3: await process_frame
	menu=current_scene
	check(menu.page=="career" and career.d.sessions==3 and career.d.skills==[63,60,60,60],"Leaving practice preserves training blocks")
	for i in 3:
		menu.screen.get_node("Drill"+str(i)).pressed.emit()
		await scene_changed
		await practice(current_scene,i)
		menu=current_scene
		check(menu.page=="career" and career.d.sessions==2-i,"Finish drill "+str(i))
	check(career.d.skills==[64,62,61,60] and career.ready(),"Three skills and coaching")
	await shot("booked")
	menu.hub.go("Rankings")
	menu.screen.get_node("View2").pressed.emit()
	menu.screen.get_node("DivNext").pressed.emit()
	await shot("global")
	check(not menu.screen.has_node("League2"),"Rankings are read only for transfers")
	check(career.d.league==0 and career.d.division==3 and career.d.bouts==72,"Browse other league and division")
	menu.hub.go("Office")
	var booked=career.opponent_name()
	menu.screen.get_node("Tab6").pressed.emit()
	menu.screen.get_node("Slot1").pressed.emit()
	menu.screen.get_node("NextAction").pressed.emit()
	check(menu.career.ready() and menu.career.d.player.dye==1 and menu.career.opponent_name()==booked,"Resume camp")
	await tap(KEY_ENTER)
	check(menu.page=="tape" and menu.broadcast.cards[1].name==booked,"Career tape")
	await create_timer(.48).timeout
	await shot("tape")
	await tap(KEY_ENTER)
	for i in 4: await process_frame
	arena=current_scene
	check(arena.ranked and arena.banner=="" and arena.hud.career_enabled,"Career live")
	check(arena.hud.scorebug.player_name=="BANKS" and arena.cpu.body.profile.name==booked and arena.brain.style==arena.cpu.body.profile.style,"Real booked matchup")
	check(arena.player.guard_bonus>0 and arena.player.punch_bonus>0,"Live training boosts")
	check(arena.player.body.lower.shorts_material.albedo_color.is_equal_approx(Color(arena.career.SHORTS[arena.career.shorts_index][1])),"Career kit")
	# Simulate promotion thresholds without finishing a bout or writing the career save.
	arena.set_physics_process(false)
	arena.hud.scorebug.advance(1.)
	var original_wins=arena.career.wins
	for wins in [0,1,2,4,5]:
		arena.career.wins=wins
		arena.career.d.league=arena.career.unlocked()
		arena.hud.set_career(arena.career,true)
		var expected="HFL" if wins<2 else ("NC" if wins<5 else "APEX")
		check(arena.hud.overlay.promotion_mark==expected,"Promotion at %d wins: %s"%[wins,expected])
		if wins in [0,2,5]:
			arena.venue.free()
			arena.venue=preload("res://venue.gd").new()
			arena.venue.level=arena.career.d.league
			arena.add_child(arena.venue)
			check(arena.venue.has_node("Architecture"),"Load Blender hall "+expected)
			arena.frame(1)
			await process_frame
			await process_frame
			await shot("promotion-"+expected)
	arena.hud.set_career(arena.career,false)
	check(arena.hud.overlay.promotion_mark=="HFL","Exhibition independent of career progress")
	arena.career.wins=original_wins
	arena.career.d.league=0
	arena.hud.set_career(arena.career,true)
	arena.player.position=Vector3(-.6,0,0)
	arena.cpu.position=-arena.player.position
	var g=arena.ground
	g.shoot(arena,1)
	for i in 130: g.step(arena,1./60)
	check(g.state==g.DOWN,"Career takedown")
	g.rise(arena)
	for i in 40: g.step(arena,1./60)
	check(g.state==g.STANDING and is_equal_approx(arena.player.scale.y,178./177.) and is_equal_approx(arena.cpu.scale.y,arena.cpu.body.profile.cm/177.),"Height after standing")
	arena.cpu.hp=0
	arena._physics_process(.016)
	check(arena.ended and arena.career.wins==1 and arena.career.cash==360,"Career KO payout")
	await tap(KEY_ENTER)
	for i in 3: await process_frame
	check(current_scene.page=="career" and current_scene.career.d.event>=0,"Return to career event")
	await shot("event")
	current_scene.screen.get_node("Event1").pressed.emit()
	current_scene.hub.go("Feed")
	await shot("feed")
	current_scene.screen.get_node("Like0").pressed.emit()
	check(current_scene.career.d.posts[0].liked,"Like post")
	current_scene.hub.go("Rivalries")
	check(current_scene.career.rival_id()==-2,"No automatic rival")
	current_scene.screen.get_node("ChooseRival").pressed.emit()
	await shot("rematch")
	current_scene.hub.go("Gym")
	current_scene.screen.get_node("OpenGym").pressed.emit()
	await shot("open-training")
	current_scene.screen.get_node("Drill3").pressed.emit()
	await scene_changed
	await practice(current_scene,3)
	check(current_scene.career.d.skills[3]==61,"Free training")
	var saved=preload("res://career.gd").new(path)
	check(saved.load_slot(1) and saved.wins==1 and saved.d.event==-1 and saved.d.history.size()==1,"Event persisted")
	var spare=preload("res://career.gd").new(path)
	check(spare.create(2,saved.d.player,0) and spare.book(0),"Spare slot for delete test")
	current_scene.hub.go("Saves")
	current_scene.screen.get_node("Delete2").pressed.emit()
	await shot("delete-slot")
	current_scene.screen.get_node("CancelDelete").pressed.emit()
	check(saved.exists(2),"Cancel keeps save")
	current_scene.screen.get_node("Delete2").pressed.emit()
	current_scene.screen.get_node("ConfirmDelete").pressed.emit()
	check(not saved.exists(2) and saved.exists(1),"Only selected slot and backup deleted")
	print("Reload ",path)
	current_scene.queue_free()
	await create_timer(.45).timeout
	quit(1 if failed else 0)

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

func run():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://dist"))
	seed(456)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var menu=current_scene
	check(menu.page=="home" and menu.art.size()==3,"Clubhouse boot")
	await shot("home")
	await tap(KEY_ENTER)
	check(menu.page=="exhibition","Enter opens Exhibition")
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
			test_options.levels[1]=31
			check(test_options.save()==OK and preload("res://game_settings.gd").new(path).levels[1]==31,"Saved crowd level reloads independently")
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
	menu.screen.get_node("CareerMode").grab_focus()
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	for i in 4: await process_frame
	arena=current_scene
	check(arena.ranked and arena.banner=="" and arena.hud.career_enabled,"Career live")
	check(arena.player.body.lower.shorts_material.albedo_color.is_equal_approx(Color(arena.career.SHORTS[arena.career.shorts_index][1])),"Career kit")
	# Simulate promotion thresholds without finishing a bout or writing the career save.
	arena.set_physics_process(false)
	arena.hud.scorebug.advance(1.)
	var original_wins=arena.career.wins
	for wins in [0,1,2,4,5]:
		arena.career.wins=wins
		arena.hud.set_career(arena.career,true)
		var expected="HFL" if wins<2 else ("NC" if wins<5 else "APEX")
		check(arena.hud.overlay.promotion_mark==expected,"Promotion at %d wins: %s"%[wins,expected])
		if wins in [0,2,5]:
			arena.frame(1)
			await shot("promotion-"+expected)
	arena.hud.set_career(arena.career,false)
	check(arena.hud.overlay.promotion_mark=="HFL","Exhibition independent of career progress")
	arena.career.wins=original_wins
	arena.hud.set_career(arena.career,true)
	arena.ended=true
	arena.banner="DECISION\nENTER   /   REMATCH"
	await tap(KEY_ENTER)
	for i in 3: await process_frame
	check(current_scene.page=="career","Return to career without saving a fake result")
	current_scene.queue_free()
	await create_timer(.45).timeout
	quit(1 if failed else 0)

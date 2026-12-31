extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	physics_interpolation=false
	var scene = load("res://Arena.tscn").instantiate()
	root.add_child(scene)
	if not scene.is_physics_processing() or scene.get("camera")==null:
		push_error("Arena initialization did not complete")
		quit(1)
		return
	scene.set_physics_process(false)
	# Exercise the palette in memory without saving to the player's career.
	scene.ranked=true
	var saved_kit=scene.career.shorts_index
	for index in scene.career.SHORTS.size():
		scene.career.shorts_index=index
		scene.choose_kits()
		var primary=scene.player.body.lower.shorts_material.albedo_color
		var opponent=scene.cpu.body.lower.shorts_material.albedo_color
		if not primary.is_equal_approx(Color(scene.career.SHORTS[index][1])) or primary.is_equal_approx(opponent):
			push_error("Shorts palette assignment failed")
			quit(1)
			return
	scene.career.shorts_index=saved_kit
	scene.ranked=false
	scene.choose_kits()
	print("DECISION TEST: all ",scene.career.SHORTS.size()," career colors and exhibition kit assignment")
	await process_frame
	if DisplayServer.get_name() != "headless":
		for i in 5:
			await RenderingServer.frame_post_draw
		preload("res://capture_frame.gd").save(root.get_texture().get_image(),"intro",scene.hud.build_tag.text)
	var key = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ENTER
	scene._input(key)
	scene.brain.rng.seed = 123
	scene.frame(1)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		preload("res://capture_frame.gd").save(root.get_texture().get_image(),"fight",scene.hud.build_tag.text)
	for i in 600:
		scene._physics_process(1.0/60)
	print("Player health after 10s: ",scene.player.hp)
	if scene.player.hp>=100:
		quit(1)
		return
	for i in 3:
		scene.seconds = .001
		scene._physics_process(.016)
		print(scene.banner)
		scene._input(key)
	# A rematch creates a fresh brain. Restore the test seed so the
	# scripted KO setup cannot randomly become a timed block.
	scene.brain.rng.seed = 123
	scene.cpu.hp = 1
	scene.cpu.position = scene.player.position+Vector3.RIGHT
	scene.player.start(1)
	for i in 17:
		scene._physics_process(1.0/60)
		if i==0 and scene.cpu.body.head.global_position.y<1.3:
			push_error("Relocation left the rematch fighter anchored at the old corner")
			quit(1)
			return
	print(scene.banner)
	var ok=scene.ended and scene.cpu.hp<=0
	for i in 150:
		scene._physics_process(1.0/60)
	print("KO head height: ",scene.cpu.body.head.global_position.y)
	ok=ok and scene.cpu.body.head.global_position.y<.24
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		preload("res://capture_frame.gd").save(root.get_texture().get_image(),"ko",scene.hud.build_tag.text)
	scene._input(key)
	ok=ok and scene.cpu.hp==100 and scene.cpu.body.head.global_position.y>1.4 and scene.banner==""
	print("KO, floor and rematch: ",ok)
	print("Maximum joint length error: ",scene.player.body.max_error)
	scene.queue_free()
	for i in 6:
		await process_frame
	quit(0 if ok else 1)
